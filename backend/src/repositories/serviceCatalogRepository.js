module.exports = function createServiceCatalogRepository(pool) {
  return {
    async listActiveByCategory(category) {
      const [rows] = await pool.execute(
        `SELECT service.id, service.nombre, ? AS categoria, service.descripcion,
                service.grupo, service.costo, service.duracion_min, service.orden
         FROM servicios AS service
         WHERE service.activo = TRUE
           AND (? <> 'pedicura' OR service.nombre <> 'Manicura')
           AND (
             service.categoria = ?
             OR (
               ? = 'pedicura' AND service.categoria = 'manicura'
               AND NOT EXISTS (
                 SELECT 1
                 FROM servicios AS pedicure
                 WHERE pedicure.activo = TRUE
                   AND pedicure.categoria = 'pedicura'
                   AND pedicure.nombre = service.nombre
               )
             )
           )
         ORDER BY service.orden, service.grupo, service.nombre`,
        [category, category, category, category],
      );
      return rows.map((row) => ({ ...row, costo: Number(row.costo) }));
    },
  };
};
