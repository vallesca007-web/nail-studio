





ALTER TABLE servicios
  ADD INDEX idx_servicios_activo_nombre (activo, nombre);

ALTER TABLE manicuristas
  ADD INDEX idx_manicuristas_activo_nombre (activo, nombre);

ALTER TABLE citas
  DROP INDEX idx_citas_fecha_hora,
  DROP INDEX idx_citas_estado,
  ADD INDEX idx_citas_agenda (fecha, estado, hora, hora_fin),
  ADD INDEX idx_citas_usuario (usuario_id, fecha, hora),
  ADD INDEX idx_citas_estado_fecha (estado, fecha, hora),
  ADD INDEX idx_citas_servicio (servicio_id),
  ADD INDEX idx_citas_manicurista (manicurista_id),
  ADD CONSTRAINT chk_citas_horario CHECK (hora_fin > hora),
  ADD CONSTRAINT chk_citas_precio CHECK (precio >= 0);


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
