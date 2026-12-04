



ALTER TABLE citas
  MODIFY estado ENUM('pendiente','agendada','cancelada','rechazada') NOT NULL DEFAULT 'pendiente';
