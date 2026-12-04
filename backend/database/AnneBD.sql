CREATE TABLE IF NOT EXISTS usuarios (
  id INT AUTO_INCREMENT PRIMARY KEY,
  correo VARCHAR(120) NOT NULL,
  nombre_completo VARCHAR(160) NOT NULL DEFAULT '',
  contrasena_hash VARCHAR(255) NOT NULL,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_usuarios_correo (correo)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS servicios (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL,
  costo DECIMAL(10,2) NOT NULL,
  duracion_min INT NOT NULL,
  activo BOOLEAN NOT NULL DEFAULT TRUE,
  categoria VARCHAR(20) NOT NULL,
  grupo VARCHAR(60) NOT NULL,
  descripcion VARCHAR(255) NULL,
  orden INT NOT NULL DEFAULT 0,
  CONSTRAINT chk_servicios_costo CHECK (costo > 0),
  CONSTRAINT chk_servicios_duracion CHECK (duracion_min > 0),
  KEY idx_servicios_activo_nombre (activo, nombre)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS manicuristas (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL,
  activo BOOLEAN NOT NULL DEFAULT TRUE,
  KEY idx_manicuristas_activo_nombre (activo, nombre)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS promociones (
  id INT AUTO_INCREMENT PRIMARY KEY,
  titulo VARCHAR(120) NOT NULL,
  etiqueta VARCHAR(40) NOT NULL DEFAULT 'Promoción',
  descripcion VARCHAR(500) NOT NULL,
  fecha_fin DATE NULL,
  activo BOOLEAN NOT NULL DEFAULT TRUE,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_promociones_activo_fecha_fin (activo, fecha_fin)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS citas (
  id INT AUTO_INCREMENT PRIMARY KEY,
  servicio_id INT NOT NULL,
  usuario_id INT NOT NULL,
  manicurista_id INT NULL,
  fecha DATE NOT NULL,
  hora TIME NOT NULL,
  hora_fin TIME NOT NULL,
  precio DECIMAL(10,2) NOT NULL,
  telefono VARCHAR(32) NULL,
  estado ENUM('pendiente','agendada','cancelada','rechazada') NOT NULL DEFAULT 'pendiente',
  google_event_id VARCHAR(255) NULL,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_citas_horario CHECK (hora_fin > hora),
  CONSTRAINT chk_citas_precio CHECK (precio >= 0),
  CONSTRAINT fk_citas_servicio FOREIGN KEY (servicio_id) REFERENCES servicios (id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_citas_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios (id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_citas_manicurista FOREIGN KEY (manicurista_id) REFERENCES manicuristas (id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  KEY idx_citas_agenda (fecha, estado, hora, hora_fin),
  KEY idx_citas_usuario (usuario_id, fecha, hora),
  KEY idx_citas_estado_fecha (estado, fecha, hora),
  KEY idx_citas_servicio (servicio_id),
  KEY idx_citas_manicurista (manicurista_id)
) ENGINE=InnoDB;



INSERT INTO servicios
  (nombre, costo, duracion_min, activo, categoria, grupo, descripcion, orden)
SELECT 'Manicura', 390.00, 60, TRUE, 'manicura', 'Manicura',
       'Cuidado de uñas naturales, limado y acabado limpio.', 1
WHERE NOT EXISTS (
  SELECT 1 FROM servicios WHERE nombre = 'Manicura' AND categoria = 'manicura'
);

INSERT INTO servicios
  (nombre, costo, duracion_min, activo, categoria, grupo, descripcion, orden)
SELECT 'Esmaltado permanente', 450.00, 60, TRUE, 'manicura', 'Color',
       'Color en gel de larga duración con preparación de la uña.', 2
WHERE NOT EXISTS (
  SELECT 1 FROM servicios
  WHERE nombre = 'Esmaltado permanente' AND categoria = 'manicura'
);

INSERT INTO servicios
  (nombre, costo, duracion_min, activo, categoria, grupo, descripcion, orden)
SELECT 'Uñas esculturales', 790.00, 120, TRUE, 'manicura', 'Acrílico / PolyGel',
       'Extensión esculpida y terminada al largo que prefieras.', 3
WHERE NOT EXISTS (
  SELECT 1 FROM servicios
  WHERE nombre = 'Uñas esculturales' AND categoria = 'manicura'
);

INSERT INTO servicios
  (nombre, costo, duracion_min, activo, categoria, grupo, descripcion, orden)
SELECT 'Pedicura', 490.00, 60, TRUE, 'pedicura', 'Pedicura',
       'Limpieza, cuidado de uñas y suavizado de los pies.', 1
WHERE NOT EXISTS (
  SELECT 1 FROM servicios WHERE nombre = 'Pedicura' AND categoria = 'pedicura'
);

INSERT INTO servicios
  (nombre, costo, duracion_min, activo, categoria, grupo, descripcion, orden)
SELECT 'Softgel', 690.00, 90, TRUE, 'manicura', 'Acrílico / PolyGel',
       'Extensión ligera con acabado uniforme y natural.', 4
WHERE NOT EXISTS (
  SELECT 1 FROM servicios WHERE nombre = 'Softgel' AND categoria = 'manicura'
);

INSERT INTO servicios
  (nombre, costo, duracion_min, activo, categoria, grupo, descripcion, orden)
SELECT 'Poligel', 750.00, 90, TRUE, 'manicura', 'Acrílico / PolyGel',
       'Refuerzo y extensión con estructura resistente y ligera.', 5
WHERE NOT EXISTS (
  SELECT 1 FROM servicios WHERE nombre = 'Poligel' AND categoria = 'manicura'
);

UPDATE servicios SET categoria = 'manicura', grupo = 'Manicura',
  descripcion = 'Cuidado de uñas naturales, limado y acabado limpio.', orden = 1
WHERE nombre = 'Manicura' AND categoria = 'manicura';
UPDATE servicios SET categoria = 'manicura', grupo = 'Color',
  descripcion = 'Color en gel de larga duración con preparación de la uña.', orden = 2
WHERE nombre = 'Esmaltado permanente' AND categoria = 'manicura';
UPDATE servicios SET categoria = 'manicura', grupo = 'Acrílico / PolyGel',
  descripcion = 'Extensión esculpida y terminada al largo que prefieras.', orden = 3
WHERE nombre = 'Uñas esculturales' AND categoria = 'manicura';
UPDATE servicios SET categoria = 'pedicura', grupo = 'Pedicura',
  descripcion = 'Limpieza, cuidado de uñas y suavizado de los pies.', orden = 1
WHERE nombre = 'Pedicura' AND categoria = 'pedicura';
UPDATE servicios SET categoria = 'manicura', grupo = 'Acrílico / PolyGel',
  descripcion = 'Extensión ligera con acabado uniforme y natural.', orden = 4
WHERE nombre = 'Softgel' AND categoria = 'manicura';
UPDATE servicios SET categoria = 'manicura', grupo = 'Acrílico / PolyGel',
  descripcion = 'Refuerzo y extensión con estructura resistente y ligera.', orden = 5
WHERE nombre = 'Poligel' AND categoria = 'manicura';

CREATE TEMPORARY TABLE IF NOT EXISTS annebd_catalog_seed (
  nombre VARCHAR(100) NOT NULL PRIMARY KEY,
  costo DECIMAL(10,2) NOT NULL,
  duracion_min INT NOT NULL,
  activo BOOLEAN NOT NULL DEFAULT TRUE,
  categoria VARCHAR(20) NOT NULL,
  grupo VARCHAR(60) NOT NULL,
  descripcion VARCHAR(255) NULL,
  orden INT NOT NULL
) ENGINE=MEMORY;

TRUNCATE TABLE annebd_catalog_seed;

INSERT INTO annebd_catalog_seed
  (nombre, costo, duracion_min, activo, categoria, grupo, descripcion, orden)
VALUES
  ('TIP #1', 200, 60, TRUE, 'manicura', 'TIP', '1 color; 2 glitter o color diferente en 2 uñas.', 101),
  ('TIP #2', 250, 60, TRUE, 'manicura', 'TIP', NULL, 102),
  ('TIP #3', 300, 60, TRUE, 'manicura', 'TIP', NULL, 103),
  ('TIP #4', 350, 60, TRUE, 'manicura', 'TIP', NULL, 104),
  ('TIP #5', 400, 60, TRUE, 'manicura', 'TIP', NULL, 105),
  ('TIP #6', 450, 60, TRUE, 'manicura', 'TIP', NULL, 106),
  ('TIP #7', 500, 60, TRUE, 'manicura', 'TIP', NULL, 107),
  ('TIP #8', 550, 60, TRUE, 'manicura', 'TIP', NULL, 108),
  ('TIP #9', 600, 60, TRUE, 'manicura', 'TIP', NULL, 109),
  ('TIP #10', 650, 60, TRUE, 'manicura', 'TIP', NULL, 110),
  ('TIP #11', 700, 60, TRUE, 'manicura', 'TIP', NULL, 111),
  ('TIP #12', 750, 60, TRUE, 'manicura', 'TIP', NULL, 112),
  ('TIP #13', 800, 60, TRUE, 'manicura', 'TIP', NULL, 113),
  ('Escultural #1', 250, 60, TRUE, 'manicura', 'Escultural', NULL, 201),
  ('Escultural #2', 300, 60, TRUE, 'manicura', 'Escultural', NULL, 202),
  ('Escultural #3', 350, 60, TRUE, 'manicura', 'Escultural', NULL, 203),
  ('Escultural #4', 400, 60, TRUE, 'manicura', 'Escultural', NULL, 204),
  ('Escultural #5', 450, 60, TRUE, 'manicura', 'Escultural', NULL, 205),
  ('Escultural #6', 500, 60, TRUE, 'manicura', 'Escultural', NULL, 206),
  ('Escultural #7', 550, 60, TRUE, 'manicura', 'Escultural', NULL, 207),
  ('Escultural #8', 600, 60, TRUE, 'manicura', 'Escultural', NULL, 208),
  ('Escultural #9', 650, 60, TRUE, 'manicura', 'Escultural', NULL, 209),
  ('Escultural #10', 700, 60, TRUE, 'manicura', 'Escultural', NULL, 210),
  ('Escultural #11', 750, 60, TRUE, 'manicura', 'Escultural', NULL, 211),
  ('Escultural #12', 800, 60, TRUE, 'manicura', 'Escultural', NULL, 212),
  ('Escultural #13', 850, 60, TRUE, 'manicura', 'Escultural', NULL, 213),
  ('Acrílico', 20, 60, TRUE, 'manicura', 'Costos extra', NULL, 301),
  ('Gel SP', 15, 60, TRUE, 'manicura', 'Costos extra', NULL, 302),
  ('Glitter gel', 10, 60, TRUE, 'manicura', 'Costos extra', NULL, 303),
  ('Aplicación Gel', 150, 60, TRUE, 'manicura', 'Aplicación Gel',
   'Incluye 1 color y glitter en 2 uñas.', 401),
  ('Espejo', 15, 60, TRUE, 'manicura', 'Efectos', 'Precio por uña.', 501),
  ('Aurora', 15, 60, TRUE, 'manicura', 'Efectos', 'Precio por uña.', 502),
  ('Azúcar', 20, 60, TRUE, 'manicura', 'Efectos', 'Precio por uña.', 503),
  ('Unicornio', 15, 60, TRUE, 'manicura', 'Efectos', 'Precio por uña.', 504),
  ('Ojo de gato', 20, 60, TRUE, 'manicura', 'Efectos', 'Precio por uña.', 505),
  ('Mármol', 30, 60, TRUE, 'manicura', 'Efectos', 'Precio por uña.', 506),
  ('Cromo', 15, 60, TRUE, 'manicura', 'Efectos', 'Precio por uña.', 507),
  ('Papel oro', 10, 60, TRUE, 'manicura', 'Efectos', 'Precio por uña.', 508),
  ('Flacke', 10, 60, TRUE, 'manicura', 'Efectos', 'Precio por uña.', 509),
  ('Blooming', 15, 60, TRUE, 'manicura', 'Efectos', 'Precio por uña.', 510),
  ('Encapsulado', 10, 60, TRUE, 'manicura', 'Efectos', 'Precio por uña.', 511),
  ('Glaseado', 10, 60, TRUE, 'manicura', 'Efectos', 'Precio por uña.', 512),
  ('Neón', 8, 60, TRUE, 'manicura', 'Efectos', 'Precio por uña.', 513),
  ('Cristal mini (pz)', 2, 60, TRUE, 'manicura', 'Decoración', NULL, 601),
  ('Cristal mediano (pz)', 3, 60, TRUE, 'manicura', 'Decoración', NULL, 602),
  ('Cristal grande (pz)', 5, 60, TRUE, 'manicura', 'Decoración', NULL, 603),
  ('Naturaleza (pz)', 2, 60, TRUE, 'manicura', 'Decoración', NULL, 604),
  ('Foil', 10, 60, TRUE, 'manicura', 'Decoración', NULL, 605),
  ('Acetatos (pz)', 1, 60, TRUE, 'manicura', 'Decoración', NULL, 606),
  ('Hoja oro', 5, 60, TRUE, 'manicura', 'Decoración', NULL, 607),
  ('Cristal Pixie', 35, 60, TRUE, 'manicura', 'Decoración', NULL, 608),
  ('Polar lights', 30, 60, TRUE, 'manicura', 'Decoración', NULL, 609),
  ('Flor resina (pz)', 5, 60, TRUE, 'manicura', 'Decoración', NULL, 610),
  ('Rubber #1', 200, 60, TRUE, 'manicura', 'Rubber',
   'Incluye 1 color, glitter o color diferente en 2 uñas y acabado natural.', 701),
  ('Rubber #1.5', 250, 60, TRUE, 'manicura', 'Rubber', NULL, 702),
  ('Retiro Acrílico', 100, 60, TRUE, 'manicura', 'Retiros', NULL, 801),
  ('Retiro Gel', 70, 60, TRUE, 'manicura', 'Retiros', NULL, 802);

INSERT INTO servicios
  (nombre, costo, duracion_min, activo, categoria, grupo, descripcion, orden)
SELECT seed.nombre, seed.costo, seed.duracion_min, seed.activo, seed.categoria,
       seed.grupo, seed.descripcion, seed.orden
FROM annebd_catalog_seed AS seed
LEFT JOIN servicios AS existing
  ON existing.nombre = seed.nombre AND existing.categoria = seed.categoria
WHERE existing.id IS NULL;

INSERT INTO servicios
  (nombre, costo, duracion_min, activo, categoria, grupo, descripcion, orden)
SELECT manicure.nombre, manicure.costo, manicure.duracion_min, manicure.activo,
       'pedicura', manicure.grupo, manicure.descripcion, manicure.orden
FROM servicios AS manicure
LEFT JOIN servicios AS pedicure
  ON pedicure.nombre = manicure.nombre AND pedicure.categoria = 'pedicura'
WHERE manicure.categoria = 'manicura'
  AND manicure.nombre <> 'Manicura'
  AND pedicure.id IS NULL;

UPDATE servicios SET activo = FALSE
WHERE categoria = 'pedicura' AND nombre = 'Manicura';

DROP TEMPORARY TABLE annebd_catalog_seed;

INSERT INTO manicuristas (nombre, activo)
SELECT 'Manicurista de prueba', TRUE
WHERE NOT EXISTS (
  SELECT 1 FROM manicuristas WHERE nombre = 'Manicurista de prueba'
);

INSERT INTO promociones (titulo, etiqueta, descripcion, fecha_fin, activo)
SELECT 'Bienvenida al estudio', '10% OFF',
       'Recibe 10% de descuento en tu primera visita. Muestra esta promoción al reservar.',
       NULL, TRUE
WHERE NOT EXISTS (
  SELECT 1 FROM promociones WHERE titulo = 'Bienvenida al estudio'
);
