# Anne Nail Studio

Aplicacion Flutter, API Node.js, MySQL local y Google Calendar.

## Requisitos

- Windows 10/11.
- Node.js 20 o posterior.
- MySQL 8.x en `127.0.0.1:3306`.
- Flutter SDK.
- Cuenta de Google Calendar y cuenta de servicio con permiso sobre el calendario.

## Base de datos

El proyecto usa la base `AnneBD`. El archivo consolidado
`backend/database/AnneBD.sql` contiene el esquema y los datos iniciales de
servicios y promociones. La semilla se puede volver a aplicar sin duplicar
servicios; el catálogo se ofrece en ambas categorías, excepto el servicio
base «Manicura», que solo aparece en Manicura.

Para crear la base y el usuario de la app:

```powershell
npm run db:setup
```

Los comandos SQL piden la contraseña root de MySQL en la terminal y no la
guardan. Para evitar escribirla cada vez, define `DB_ROOT_PASSWORD` en `.env`.
`db:schema` aplica el esquema y ajustes compatibles sin borrar filas.

`db:upgrade` es una migración histórica para bases creadas con un esquema
anterior; ejecútala solo si esa base todavía requiere esos índices. También
copia a Pedicura los servicios de Manicura que aún no estén en esa categoría.

`db:reset` borra la base `AnneBD` completa y la vuelve a crear. Es destructivo;
no lo uses para actualizar una base con datos que deban conservarse.

La consolidación de los archivos SQL no copia datos de bases MySQL existentes
ni elimina esas bases. Respalda y migra los datos reales por separado antes de
cambiar `DB_NAME` si necesitas conservar clientes o citas de otra base.

Archivos SQL que permanecen:

- `backend/database/AnneBD.sql`
- `backend/database/ensure.sql`
- `backend/database/setup-local.sql`
- `backend/database/upgrade.sql`

## Variables de entorno

```dotenv
DB_HOST=127.0.0.1
DB_PORT=3306
DB_NAME=AnneBD
DB_USER=anne_nail_app
DB_PASSWORD=generada-por-env-init
JWT_SECRET=generado-por-env-init

# Opcional: sin calendario ni credenciales la agenda se controla solo con MySQL.
GOOGLE_CALENDAR_ID=tu-calendario@group.calendar.google.com
GOOGLE_APPLICATION_CREDENTIALS=./backend/.credentials/service-account.json
GOOGLE_OAUTH_CLIENT_ID=tu-client-id-web.apps.googleusercontent.com

TIMEZONE=America/Mexico_City
BUSINESS_OPEN_HOUR=9
BUSINESS_CLOSE_HOUR=18
BUSINESS_CLOSE_MINUTE=0
BUSINESS_DAYS=1,2,3,4,5,6
SLOT_INTERVAL_MINUTES=120

ADMIN_USER=anneadmin
ADMIN_PASSWORD_HASH=
```

Crea el `.env` en la raiz del repo con `env:init`: copia `.env.example`, genera
`JWT_SECRET` (64 caracteres hexadecimales) y `DB_PASSWORD` (aleatoria), y si ya
existe un `.env` conserva sus valores y solo agrega los que falten. En ese caso,
cambia `DB_NAME` a `AnneBD` antes de ejecutar los comandos SQL; no se copian
automáticamente datos de una base anterior.

```powershell
npm run env:init
notepad .env
```

## Ejecutar

Backend:

```powershell
cd backend
npm install
npm start
```

Puerto:

```text
http://localhost:3000
```

Panel administrativo:

```text
http://localhost:3000/admin/
```

Desarrollo del backend:

```powershell
npm run dev
```

Flutter:

```powershell
flutter pub get
flutter devices
flutter run -d emulator-5554
```

Android Emulator usa `http://10.0.2.2:3000/api`.
Flutter Web usa `http://localhost:3000/api`.

## Endpoints

| Metodo | URL | Entrada | Respuesta | Codigos |
|---|---|---|---|---|
| POST | `/api/auth/register` | `{nombre_completo, correo, contrasena}` | Usuario creado | 201,400,409,500 |
| POST | `/api/auth/login` | `{correo, contrasena}` | `{token, nombre_completo, correo, id}` | 200,400,401,500 |
| GET | `/api/health` | Ninguna | Estado de API y MySQL | 200,503 |
| GET | `/api/servicios?categoria=manicura` o `pedicura` | Categoría | Servicios activos ordenados para el catálogo | 200,400,500 |
| GET | `/api/availability` | `date`, `serviceId` | Horarios por mañana y tarde | 200,400,404,502 |
| POST | `/api/appointments` | `servicio_id`, `fecha`, `hora`, `telefono?` con Bearer JWT | Cita pendiente | 201,400,401,404,409,502,500 |
| GET | `/api/appointments/mine` | Bearer JWT | Citas propias | 200,401,500 |
| PUT | `/api/appointments/:id` | `servicio_id`, `fecha`, `hora` con Bearer JWT | Actualiza una cita propia pendiente o agendada | 200,400,401,404,409,502,500 |
| GET | `/api/availability/week` | `date`, `serviceId`; opcional `appointmentId` con Bearer JWT | Horarios semanales; al editar, excluye la cita propia de la disponibilidad | 200,400,401,404,502 |
| POST | `/api/admin/login` | `{user, password}` | Cookie JWT | 200,400,401 |
| GET/POST/PUT/DELETE | `/api/admin/*` | Datos administrativos | CRUD y confirmacion | 401,400,404,409,500 |
| POST | `/api/admin/appointments/:id/reject` | Cookie admin | Rechaza una cita `pendiente` | 200,401,404,409 |
| POST | `/api/admin/appointments/:id/cancel` | Cookie admin | Cancela una cita `pendiente` o `agendada` | 200,401,404,409 |
| GET | `/admin/` | Ninguna | Panel HTML | 200 |

## Formato de fechas y horas

La API responde siempre `fecha` como `YYYY-MM-DD` y `hora` / `hora_fin` como
`HH:MM`, sin segundos ni zona horaria, en `POST /api/appointments`,
`GET /api/appointments/mine` y `/api/admin/appointments`.

La conexion usa `dateStrings: ['DATE']`, de modo que MySQL entrega la fecha como
texto y no la convierte a UTC: una cita del 24 a las 10:00 no cambia de dia por
la zona horaria del estudio (`America/Mexico_City`).

La app arma el `DateTime` con `parseStudioDateTime` (`lib/utils/date_time.dart`),
que tolera `2026-11-24`, `2026-11-24T00:00:00.000Z`, `10:00` y `10:00:00`.

## Pruebas

```powershell
cd backend
npm test
cd ..
flutter analyze
```

Pruebas manuales recomendadas:

1. Crear una cuenta ingresando nombre y apellido, y luego iniciar sesión.
2. Elegir un servicio activo en la app y tocar **RESERVAR**.
3. Seleccionar fecha y horario, y confirmar la reserva.
4. Verificar que la cita aparece en Mis citas con estado `pendiente`.
5. Editar una cita próxima desde Mis citas y guardar un nuevo servicio, fecha y horario.
6. Confirmar desde `/admin/` y comprobar nombre, correo y teléfono.
7. Desactivar un servicio desde el panel y comprobar que desaparece de la app,
   pero permanece en el panel para reactivarlo.

## Problema: "No pudimos conectar con el servidor"

Ese mensaje aparece cuando la app no alcanza la API, no cuando MySQL falla.
Comprueba en este orden:

1. La API debe estar corriendo (`npm start` en `backend/`) y responder en
   <http://localhost:3000/api/health>.
2. Emulador Android: usa `http://10.0.2.2:3000/api`, que es el valor por defecto.
3. Flutter Web/Chrome: usa `http://localhost:3000/api`; la API permite
   peticiones desde `localhost` en cualquier puerto.
4. Teléfono físico: la computadora y el teléfono deben estar en la misma red y
   la dirección de la API debe configurarse en `lib/config/app_config.dart`
   antes de compilar.
5. Firewall de Windows: permite Node.js en la red privada.

## Seguridad

- No subas `.env`.
- No subas `backend/.credentials/`.
- No subas `backend/database/backups/`.
- No pongas contrasenas ni client secrets en el codigo.
- Rota secretos que hayan sido compartidos.
