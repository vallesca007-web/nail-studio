const test = require('node:test');
const assert = require('node:assert/strict');

const { app, pool } = require('../src/server');
const { dateInTimeZone } = require('../src/services/dateTime');
const googleCalendar = require('../src/services/googleCalendar');

const phone = '6565550199';


test.after(async () => {
  await pool.end();
});

async function startServer() {
  const server = app.listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  return { server, base: `http://127.0.0.1:${server.address().port}` };
}

async function registerClient(base, email) {
  const registered = await fetch(`${base}/api/auth/register`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      nombre_completo: 'Cliente De Prueba',
      correo: email,
      contrasena: 'TestSeguro123!',
    }),
  });
  assert.equal(registered.status, 201);
  const { id } = await registered.json();

  const logged = await fetch(`${base}/api/auth/login`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ correo: email, contrasena: 'TestSeguro123!' }),
  });
  assert.equal(logged.status, 200);
  return { id, token: (await logged.json()).token };
}

async function cleanup(userId) {
  if (!userId) return;
  await pool.execute('DELETE FROM citas WHERE usuario_id = ?', [userId]);
  await pool.execute('DELETE FROM usuarios WHERE id = ?', [userId]);
}



test('una cita del 2026-11-24 a las 10:00 se devuelve con esa fecha y hora', async () => {
  const { server, base } = await startServer();
  const email = `fechas-${Date.now()}@example.com`;
  let userId;
  try {
    const session = await registerClient(base, email);
    userId = session.id;
    await pool.execute(
      `INSERT INTO citas (servicio_id, usuario_id, fecha, hora, hora_fin, precio, telefono, estado)
       VALUES (1, ?, '2026-11-24', '10:00:00', '11:00:00', 45, ?, 'pendiente')`,
      [userId, phone],
    );

    const response = await fetch(`${base}/api/appointments/mine`, {
      headers: { authorization: `Bearer ${session.token}` },
    });
    assert.equal(response.status, 200);
    const citas = await response.json();
    assert.equal(citas.length, 1);
    assert.equal(citas[0].fecha, '2026-11-24');
    assert.equal(citas[0].hora, '10:00');
  } finally {
    await cleanup(userId);
    await new Promise((resolve) => server.close(resolve));
  }
});

test('una clienta solo puede cancelar su propia cita activa', async () => {
  const { server, base } = await startServer();
  const suffix = Date.now();
  let ownerId;
  let otherId;
  let appointmentId;
  try {
    const owner = await registerClient(base, `cancelar-${suffix}@example.com`);
    const other = await registerClient(base, `otra-${suffix}@example.com`);
    ownerId = owner.id;
    otherId = other.id;
    const [result] = await pool.execute(
      `INSERT INTO citas (servicio_id, usuario_id, fecha, hora, hora_fin, precio, telefono, estado)
       VALUES (1, ?, '2030-01-02', '10:00:00', '11:00:00', 45, ?, 'pendiente')`,
      [ownerId, phone],
    );
    appointmentId = result.insertId;

    let response = await fetch(`${base}/api/appointments/${appointmentId}/cancel`, {
      method: 'POST',
      headers: { authorization: `Bearer ${other.token}` },
    });
    assert.equal(response.status, 404);
    const [unchanged] = await pool.execute(
      'SELECT estado FROM citas WHERE id = ?',
      [appointmentId],
    );
    assert.equal(unchanged[0].estado, 'pendiente');

    response = await fetch(`${base}/api/appointments/${appointmentId}/cancel`, {
      method: 'POST',
      headers: { authorization: `Bearer ${owner.token}` },
    });
    assert.equal(response.status, 200);
    assert.equal((await response.json()).estado, 'cancelada');

    response = await fetch(`${base}/api/appointments/${appointmentId}/cancel`, {
      method: 'POST',
      headers: { authorization: `Bearer ${owner.token}` },
    });
    assert.equal(response.status, 409);
  } finally {
    await cleanup(ownerId);
    await cleanup(otherId);
    await new Promise((resolve) => server.close(resolve));
  }
});

test('una clienta puede editar el servicio y horario de su propia cita', async () => {
  const { server, base } = await startServer();
  const suffix = Date.now();
  const originalGetBusyRanges = googleCalendar.getBusyRanges;
  let ownerId;
  let otherId;
  let appointmentId;
  googleCalendar.getBusyRanges = async () => [];
  try {
    const owner = await registerClient(base, `editar-${suffix}@example.com`);
    const other = await registerClient(base, `editar-otra-${suffix}@example.com`);
    ownerId = owner.id;
    otherId = other.id;
    const [currentServices] = await pool.execute(
      'SELECT duracion_min FROM servicios WHERE id = 1',
    );
    const [services] = await pool.execute(
      'SELECT id FROM servicios WHERE activo = TRUE AND id <> 1 LIMIT 1',
    );
    assert.ok(services.length, 'se requiere otro servicio activo para la prueba');
    const nextService = services[0];
    let response = await fetch(
      `${base}/api/availability/week?date=2030-01-02&serviceId=1`,
    );
    assert.equal(response.status, 200);
    const originalAvailability = await response.json();
    const originalTime = [...originalAvailability.morning, ...originalAvailability.afternoon][0];
    assert.ok(originalTime, 'la fecha inicial debe tener un horario disponible');
    const originalEndMinute =
      Number(originalTime.slice(0, 2)) * 60 +
      Number(originalTime.slice(3, 5)) +
      currentServices[0].duracion_min;
    const originalEnd =
      `${String(Math.floor(originalEndMinute / 60)).padStart(2, '0')}:` +
      `${String(originalEndMinute % 60).padStart(2, '0')}:00`;
    const [result] = await pool.execute(
      `INSERT INTO citas (servicio_id, usuario_id, fecha, hora, hora_fin, precio, telefono, estado)
       VALUES (1, ?, '2030-01-02', ?, ?, 45, ?, 'pendiente')`,
      [ownerId, `${originalTime}:00`, originalEnd, phone],
    );
    appointmentId = result.insertId;

    response = await fetch(
      `${base}/api/availability/week?date=2030-01-02&serviceId=1&appointmentId=${appointmentId}`,
      { headers: { authorization: `Bearer ${owner.token}` } },
    );
    assert.equal(response.status, 200);
    const editableAvailability = await response.json();
    assert.ok(
      [...editableAvailability.morning, ...editableAvailability.afternoon]
        .includes(originalTime),
    );
    response = await fetch(
      `${base}/api/availability/week?date=2030-01-03&serviceId=${nextService.id}`,
    );
    assert.equal(response.status, 200);
    const nextAvailability = await response.json();
    const nextTime = [...nextAvailability.morning, ...nextAvailability.afternoon][0];
    assert.ok(nextTime, 'la fecha nueva debe tener un horario disponible');

    response = await fetch(`${base}/api/appointments/${appointmentId}`, {
      method: 'PUT',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${other.token}`,
      },
      body: JSON.stringify({
        servicio_id: nextService.id,
        fecha: '2030-01-03',
        hora: nextTime,
      }),
    });
    assert.equal(response.status, 404);

    response = await fetch(`${base}/api/appointments/${appointmentId}`, {
      method: 'PUT',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${owner.token}`,
      },
      body: JSON.stringify({
        servicio_id: nextService.id,
        fecha: '2030-01-03',
        hora: nextTime,
      }),
    });
    assert.equal(response.status, 200);
    const updated = await response.json();
    assert.equal(updated.servicio_id, nextService.id);
    assert.equal(updated.fecha, '2030-01-03');
    assert.equal(updated.hora, nextTime);
    const [saved] = await pool.execute(
      'SELECT servicio_id, fecha, hora, estado FROM citas WHERE id = ?',
      [appointmentId],
    );
    assert.equal(saved[0].servicio_id, nextService.id);
    assert.equal(saved[0].fecha, '2030-01-03');
    assert.equal(String(saved[0].hora).slice(0, 5), nextTime);
    assert.equal(saved[0].estado, 'pendiente');
  } finally {
    googleCalendar.getBusyRanges = originalGetBusyRanges;
    await cleanup(ownerId);
    await cleanup(otherId);
    await new Promise((resolve) => server.close(resolve));
  }
});

test('la reserva responde fecha y hora en el mismo formato que guarda', async () => {
  const { server, base } = await startServer();
  const email = `reserva-${Date.now()}@example.com`;
  let userId;
  try {
    const session = await registerClient(base, email);
    userId = session.id;


    const timeZone = process.env.TIMEZONE || 'America/Mexico_City';
    let date = '';
    for (let days = 2; days < 12; days += 1) {
      const candidate = dateInTimeZone(new Date(Date.now() + days * 86_400_000), timeZone);
      if (new Date(`${candidate}T00:00:00Z`).getUTCDay() !== 0) {
        date = candidate;
        break;
      }
    }
    assert.ok(date, 'no se encontro un dia habil futuro');

    const hours = ['10:00', '10:30', '11:00', '11:30', '12:00', '12:30', '13:00', '13:30', '14:00', '14:30', '15:00', '15:30', '16:00', '16:30', '17:00', '17:30', '18:00', '18:30'];
    let created = null;
    for (const hora of hours) {
      const response = await fetch(`${base}/api/appointments`, {
        method: 'POST',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${session.token}`,
        },
        body: JSON.stringify({ servicio_id: 1, fecha: date, hora, telefono: phone }),
      });
      if (response.status === 201) {
        created = await response.json();
        break;
      }
      assert.equal(response.status, 409, `reserva rechazada: ${await response.text()}`);
    }
    assert.ok(created, 'no quedo ningun horario libre para la prueba');
    assert.equal(created.fecha, date);
    assert.match(created.hora, /^\d{2}:\d{2}$/);
  } finally {
    await cleanup(userId);
    await new Promise((resolve) => server.close(resolve));
  }
});

test('la disponibilidad marca horarios ocupados y días sin cupo', async () => {
  const { server, base } = await startServer();
  const email = `disponibilidad-${Date.now()}@example.com`;
  const originalGetBusyRanges = googleCalendar.getBusyRanges;
  let userId;
  googleCalendar.getBusyRanges = async () => [];
  try {
    const session = await registerClient(base, email);
    userId = session.id;
    const date = '2030-01-02';
    const serviceId = 1;
    const initialResponse = await fetch(
      `${base}/api/availability/week?date=${date}&serviceId=${serviceId}`,
    );
    assert.equal(initialResponse.status, 200);
    const initial = await initialResponse.json();
    const availableTimes = [...initial.morning, ...initial.afternoon];
    assert.ok(availableTimes.length > 0, 'la fecha de prueba debe tener horarios');

    const [services] = await pool.execute(
      'SELECT duracion_min FROM servicios WHERE id = ?',
      [serviceId],
    );
    const duration = services[0].duracion_min;
    for (const time of availableTimes) {
      const startMinute = Number(time.slice(0, 2)) * 60 + Number(time.slice(3, 5));
      const endMinute = startMinute + duration;
      const end = `${String(Math.floor(endMinute / 60)).padStart(2, '0')}:${
        String(endMinute % 60).padStart(2, '0')
      }:00`;
      await pool.execute(
        `INSERT INTO citas
          (servicio_id, usuario_id, fecha, hora, hora_fin, precio, telefono, estado)
         VALUES (?, ?, ?, ?, ?, 45, ?, 'agendada')`,
        [serviceId, userId, date, `${time}:00`, end, phone],
      );
    }

    const response = await fetch(
      `${base}/api/availability/week?date=${date}&serviceId=${serviceId}`,
    );
    assert.equal(response.status, 200);
    const availability = await response.json();
    assert.equal(availability.morning.includes(availableTimes[0]), false);
    assert.equal(
      availability.unavailableMorning.includes(availableTimes[0]) ||
        availability.unavailableAfternoon.includes(availableTimes[0]),
      true,
    );
    assert.equal(
      availability.days.find((day) => day.date === date).available,
      false,
    );
  } finally {
    googleCalendar.getBusyRanges = originalGetBusyRanges;
    await cleanup(userId);
    await new Promise((resolve) => server.close(resolve));
  }
});
