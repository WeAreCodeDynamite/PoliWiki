package poliwiki.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import poliwiki.db.Database;
import poliwiki.util.DbRows;

public class CatalogoDao {

    // --- MÉTODOS DE PROFESORES Y VALORACIONES ---

    /**
     * Guarda la valoración del profesor e inserta en lote (Batch) los aspectos/tags seleccionados.
     */
    public boolean guardarValoracion(int idProfesor, Integer idUsuarioLogueado, int calificacion, List<String[]> listaAspectos) throws SQLException {
        String sql = "INSERT INTO valoraciones_profesores (id_profesor, id_usuario, calificacion_estrellas, aspecto, tipo, categoria) VALUES (?, ?, ?, ?, ?, ?)";
        
        Connection cn = null;
        PreparedStatement ps = null;
        
        try {
            cn = Database.getConnection();
            cn.setAutoCommit(false); // Transacción manual para asegurar atomicidad
            
            ps = cn.prepareStatement(sql);
            
            // Si la lista viene vacía por seguridad de flujo, agregamos un registro genérico
            if (listaAspectos == null || listaAspectos.isEmpty()) {
                ps.setInt(1, idProfesor);
                ps.setObject(2, idUsuarioLogueado);
                ps.setInt(3, calificacion);
                ps.setString(4, "Sin comentarios");
                ps.setString(5, "neutro");
                ps.setString(6, "General");
                ps.addBatch();
            } else {
                for (String[] aspecto : listaAspectos) {
                    ps.setInt(1, idProfesor);
                    ps.setObject(2, idUsuarioLogueado);
                    ps.setInt(3, calificacion);
                    ps.setString(4, aspecto[0]); // Nombre del aspecto
                    ps.setString(5, aspecto[1]); // Tipo (positivo / mejorar / neutro)
                    ps.setString(6, aspecto[2]); // Categoría (Forma de enseñar, Trato, etc.)
                    ps.addBatch();
                }
            }
            
            int[] resultados = ps.executeBatch();
            cn.commit();
            return resultados.length > 0;
            
        } catch (SQLException e) {
            if (cn != null) {
                try { cn.rollback(); } catch (SQLException ex) { ex.printStackTrace(); }
            }
            throw e;
        } finally {
            if (ps != null) ps.close();
            if (cn != null) cn.close();
        }
    }

    /**
     * Lista de manera detallada las valoraciones individuales de un profesor.
     */
    public List<Map<String, Object>> listarComentariosProfesor(int idProfesor) throws SQLException {
        String sql = "SELECT v.id_valoracion, v.calificacion_estrellas AS calificacion, v.creado_en, "
                + "COALESCE(v.aspecto, 'Sin comentarios') AS aspecto, v.tipo, v.categoria "
                + "FROM valoraciones_profesores v "
                + "WHERE v.id_profesor = ? "
                + "ORDER BY v.creado_en DESC";
        return consultar(sql, idProfesor);
    }

    /**
     * Método para verificar si un profesor ya existe en la base de datos.
     */
    public boolean existeProfesor(String nombres, String paterno, String materno) throws SQLException {
        String sql = "SELECT COUNT(*) FROM profesores WHERE nombres = ? AND apellido_paterno = ? AND (apellido_materno = ? OR (? IS NULL AND apellido_materno IS NULL))";
        
        Object maternoParam = (materno == null || materno.trim().isEmpty()) ? null : materno;
        
        try (Connection cn = Database.getConnection();
             PreparedStatement ps = cn.prepareStatement(sql)) {
            ps.setString(1, nombres);
            ps.setString(2, paterno);
            ps.setObject(3, maternoParam);
            ps.setObject(4, maternoParam);
            
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    return rs.getInt(1) > 0;
                }
            }
        }
        return false;
    }

    /**
     * SOPORTE MULTIMATERIAS: Procesa la inserción del profesor y mapea relaciones en 'profesor_materia'.
     */
    public boolean guardarProfesor(String nombres, String paterno, String materno, String correo, 
                                   int idEscuela, String nombreMateria, String nombreArchivo, 
                                   String areaAcademica) throws SQLException {
        
        String sqlProfesor = "INSERT INTO profesores (id_escuela, nombres, apellido_paterno, apellido_materno, correo, foto_url, area_academica) VALUES (?, ?, ?, ?, ?, ?, ?)";
        
        Object escuelaParam = (idEscuela > 0) ? idEscuela : null;
        Object maternoParam = (materno == null || materno.trim().isEmpty()) ? null : materno;
        Object correoParam = (correo == null || correo.trim().isEmpty()) ? null : correo;
        Object fotoParam = (nombreArchivo == null || nombreArchivo.trim().isEmpty()) ? null : nombreArchivo;
        Object areaParam = (areaAcademica == null || areaAcademica.trim().isEmpty()) ? "General" : areaAcademica;

        Connection cn = null;
        PreparedStatement psProfesor = null;
        PreparedStatement psMateriaCheck = null;
        PreparedStatement psMateriaInsert = null;
        PreparedStatement psRelacion = null;
        ResultSet rsProfesorKey = null;
        ResultSet rsMateriaCheck = null;
        ResultSet rsMateriaKey = null;

        try {
            cn = Database.getConnection();
            cn.setAutoCommit(false); 

            psProfesor = cn.prepareStatement(sqlProfesor, Statement.RETURN_GENERATED_KEYS);
            psProfesor.setObject(1, escuelaParam);
            psProfesor.setString(2, nombres);
            psProfesor.setString(3, paterno);
            psProfesor.setObject(4, maternoParam);
            psProfesor.setObject(5, correoParam);
            psProfesor.setObject(6, fotoParam);
            psProfesor.setObject(7, areaParam);

            int filasAfectadas = psProfesor.executeUpdate();

            if (filasAfectadas > 0 && nombreMateria != null && !nombreMateria.trim().isEmpty()) {
                rsProfesorKey = psProfesor.getGeneratedKeys();
                if (rsProfesorKey.next()) {
                    int idProfesorGenerado = rsProfesorKey.getInt(1);

                    String[] listaMaterias = GhentMateria(nombreMateria);
                    Set<Integer> idsMateriasVinculadas = new HashSet<>();

                    for (String materiaIndividual : listaMaterias) {
                        String materiaLimpia = materiaIndividual.trim();
                        if (materiaLimpia.isEmpty()) {
                            continue; 
                        }

                        int idMateria = 0;

                        String sqlMateriaCheck = "SELECT id_materia FROM materias WHERE nombre = ?";
                        psMateriaCheck = cn.prepareStatement(sqlMateriaCheck);
                        psMateriaCheck.setString(1, materiaLimpia);
                        rsMateriaCheck = psMateriaCheck.executeQuery();

                        if (rsMateriaCheck.next()) {
                            idMateria = rsMateriaCheck.getInt("id_materia");
                        } else {
                            String sqlMateriaInsert = "INSERT INTO materias (nombre) VALUES (?)";
                            psMateriaInsert = cn.prepareStatement(sqlMateriaInsert, Statement.RETURN_GENERATED_KEYS);
                            psMateriaInsert.setString(1, materiaLimpia);
                            psMateriaInsert.executeUpdate();

                            rsMateriaKey = psMateriaInsert.getGeneratedKeys();
                            if (rsMateriaKey.next()) {
                                idMateria = rsMateriaKey.getInt(1);
                            }
                            if (rsMateriaKey != null) rsMateriaKey.close();
                            if (psMateriaInsert != null) psMateriaInsert.close();
                        }

                        if (rsMateriaCheck != null) rsMateriaCheck.close();
                        if (psMateriaCheck != null) psMateriaCheck.close();

                        if (idProfesorGenerado > 0 && idMateria > 0 && !idsMateriasVinculadas.contains(idMateria)) {
                            String sqlRelacion = "INSERT INTO profesor_materia (id_profesor, id_materia) VALUES (?, ?)";
                            psRelacion = cn.prepareStatement(sqlRelacion);
                            psRelacion.setInt(1, idProfesorGenerado);
                            psRelacion.setInt(2, idMateria);
                            psRelacion.executeUpdate();
                            psRelacion.close(); 
                            
                            idsMateriasVinculadas.add(idMateria);
                        }
                    }
                }
            }

            cn.commit(); 
            return filasAfectadas > 0;

        } catch (SQLException e) {
            if (cn != null) {
                try { cn.rollback(); } catch (SQLException ex) { ex.printStackTrace(); }
            }
            throw e;
        } finally {
            if (rsMateriaKey != null) rsMateriaKey.close();
            if (rsMateriaCheck != null) rsMateriaCheck.close();
            if (rsProfesorKey != null) rsProfesorKey.close();
            if (psRelacion != null) psRelacion.close();
            if (psMateriaInsert != null) psMateriaInsert.close();
            if (psMateriaCheck != null) psMateriaCheck.close();
            if (psProfesor != null) psProfesor.close();
            if (cn != null) cn.close();
        }
    }

    private String[] GhentMateria(String nombreMateria) {
        return nombreMateria.split(",");
    }

    /**
     * Recupera el conteo de tags unificados de forma limpia usando TRIM.
     */
    public List<Map<String, Object>> obtenerResumenTags(int idProfesor) throws SQLException {
        String sql = "SELECT TRIM(aspecto) AS aspecto, TRIM(tipo) AS tipo, TRIM(categoria) AS categoria, COUNT(*) AS total_votos "
                + "FROM valoraciones_profesores "
                + "WHERE id_profesor = ? "
                + "GROUP BY TRIM(aspecto), TRIM(tipo), TRIM(categoria) "
                + "ORDER BY total_votos DESC";
        return consultar(sql, idProfesor);
    }

    public Map<String, Object> obtenerProfesorPorId(int idProfesor) throws SQLException {
        return obtenerDetalleProfesor(idProfesor);
    }

    /**
     * Sintaxis compatible con MySQL.
     */
    public List<Map<String, Object>> listarProfesores() throws SQLException {
        String sql = "SELECT p.id_profesor, p.nombres, p.apellido_paterno, p.apellido_materno, p.foto_url, p.area_academica, "
                + "e.siglas AS siglas_escuela, "
                + "COALESCE(GROUP_CONCAT(DISTINCT m.nombre), 'General') AS materias, "
                + "COALESCE(v_stats.promedio_rating, 0.0) AS promedio_rating, "
                + "COALESCE(v_stats.total_valoraciones, 0) AS total_valoraciones "
                + "FROM profesores p "
                + "LEFT JOIN escuelas e ON e.id_escuela = p.id_escuela "
                + "LEFT JOIN profesor_materia pm ON pm.id_profesor = p.id_profesor "
                + "LEFT JOIN materias m ON m.id_materia = pm.id_materia "
                + "LEFT JOIN ("
                + "    SELECT id_profesor, "
                + "           ROUND(AVG(calificacion_individual), 1) AS promedio_rating, "
                + "           COUNT(*) AS total_valoraciones "
                + "    FROM ("
                + "        SELECT id_profesor, id_usuario, MAX(calificacion_estrellas) AS calificacion_individual "
                + "        FROM valoraciones_profesores "
                + "        GROUP BY id_profesor, id_usuario, creado_en"
                + "    ) sub_v "
                + "    GROUP BY id_profesor"
                + ") v_stats ON v_stats.id_profesor = p.id_profesor "
                + "GROUP BY p.id_profesor, p.nombres, p.apellido_paterno, p.apellido_materno, p.foto_url, p.area_academica, e.siglas, v_stats.promedio_rating, v_stats.total_valoraciones "
                + "ORDER BY p.apellido_paterno, p.nombres";
        return consultar(sql);
    }

    /**
     * Sintaxis de GROUP_CONCAT unificada para obtener detalles del perfil.
     */
    public Map<String, Object> obtenerDetalleProfesor(int idProfesor) throws SQLException {
        String sql = "SELECT p.id_profesor, p.nombres, p.apellido_paterno, p.apellido_materno, p.correo, p.foto_url, p.area_academica, "
                + "e.siglas AS siglas_escuela, "
                + "COALESCE(GROUP_CONCAT(DISTINCT m.nombre), 'General') AS materias, "
                + "COALESCE(v_stats.promedio_rating, 0.0) AS promedio_rating, "
                + "COALESCE(v_stats.total_valoraciones, 0) AS total_valoraciones "
                + "FROM profesores p "
                + "LEFT JOIN escuelas e ON e.id_escuela = p.id_escuela "
                + "LEFT JOIN profesor_materia pm ON pm.id_profesor = p.id_profesor "
                + "LEFT JOIN materias m ON m.id_materia = pm.id_materia "
                + "LEFT JOIN ("
                + "    SELECT id_profesor, "
                + "           ROUND(AVG(calificacion_individual), 1) AS promedio_rating, "
                + "           COUNT(*) AS total_valoraciones "
                + "    FROM ("
                + "        SELECT id_profesor, id_usuario, MAX(calificacion_estrellas) AS calificacion_individual "
                + "        FROM valoraciones_profesores "
                + "        GROUP BY id_profesor, id_usuario, creado_en"
                + "    ) sub_v "
                + "    GROUP BY id_profesor"
                + ") v_stats ON v_stats.id_profesor = p.id_profesor "
                + "WHERE p.id_profesor = ? "
                + "GROUP BY p.id_profesor, p.nombres, p.apellido_paterno, p.apellido_materno, p.correo, p.foto_url, p.area_academica, e.siglas, v_stats.promedio_rating, v_stats.total_valoraciones";
        List<Map<String, Object>> res = consultar(sql, idProfesor);
        return res.isEmpty() ? null : res.get(0);
    }

    /**
     * Ejecuta una actualización relacional completa en bloque.
     */
    public boolean actualizarProfesor(int idProfesor, String nombres, String paterno, String materno, 
                                      String correo, String nombreMateria, String areaAcademica, int idEscuela) throws SQLException {
        
        String sqlUpdateProfesor = "UPDATE profesores SET id_escuela = ?, nombres = ?, apellido_paterno = ?, apellido_materno = ?, correo = ?, area_academica = ? WHERE id_profesor = ?";
        
        Connection cn = null;
        PreparedStatement psProfesor = null;
        PreparedStatement psDeleteRelaciones = null;
        PreparedStatement psMateriaCheck = null;
        PreparedStatement psMateriaInsert = null;
        PreparedStatement psRelacion = null;
        ResultSet rsMateriaCheck = null;
        ResultSet rsMateriaKey = null;

        try {
            cn = Database.getConnection();
            cn.setAutoCommit(false); 

            psProfesor = cn.prepareStatement(sqlUpdateProfesor);
            if (idEscuela > 0) psProfesor.setInt(1, idEscuela); else psProfesor.setNull(1, java.sql.Types.INTEGER);
            psProfesor.setString(2, nombres);
            psProfesor.setString(3, paterno);
            psProfesor.setString(4, (materno == null || materno.trim().isEmpty()) ? null : materno);
            psProfesor.setString(5, (correo == null || correo.trim().isEmpty()) ? null : correo);
            psProfesor.setString(6, (areaAcademica == null || areaAcademica.trim().isEmpty()) ? "General" : areaAcademica);
            psProfesor.setInt(7, idProfesor);
            
            int filasAfectadas = psProfesor.executeUpdate();

            if (filasAfectadas > 0 && nombreMateria != null) {
                String sqlDeleteOld = "DELETE FROM profesor_materia WHERE id_profesor = ?";
                psDeleteRelaciones = cn.prepareStatement(sqlDeleteOld);
                psDeleteRelaciones.setInt(1, idProfesor);
                psDeleteRelaciones.executeUpdate();

                String[] listaMaterias = GhentMateria(nombreMateria);
                Set<Integer> idsMateriasVinculadas = new HashSet<>();

                for (String materiaIndividual : listaMaterias) {
                    String materiaLimpia = materiaIndividual.trim();
                    if (materiaLimpia.isEmpty() || materiaLimpia.equalsIgnoreCase("General")) continue;

                    int idMateria = 0;

                    String sqlMateriaCheck = "SELECT id_materia FROM materias WHERE nombre = ?";
                    psMateriaCheck = cn.prepareStatement(sqlMateriaCheck);
                    psMateriaCheck.setString(1, materiaLimpia);
                    rsMateriaCheck = psMateriaCheck.executeQuery();

                    if (rsMateriaCheck.next()) {
                        idMateria = rsMateriaCheck.getInt("id_materia");
                    } else {
                        String sqlMateriaInsert = "INSERT INTO materias (nombre) VALUES (?)";
                        psMateriaInsert = cn.prepareStatement(sqlMateriaInsert, Statement.RETURN_GENERATED_KEYS);
                        psMateriaInsert.setString(1, materiaLimpia);
                        psMateriaInsert.executeUpdate();

                        rsMateriaKey = psMateriaInsert.getGeneratedKeys();
                        if (rsMateriaKey.next()) {
                            idMateria = rsMateriaKey.getInt(1);
                        }
                        if (rsMateriaKey != null) rsMateriaKey.close();
                        if (psMateriaInsert != null) psMateriaInsert.close();
                    }
                    if (rsMateriaCheck != null) rsMateriaCheck.close();
                    if (psMateriaCheck != null) psMateriaCheck.close();

                    if (idMateria > 0 && !idsMateriasVinculadas.contains(idMateria)) {
                        String sqlRelacion = "INSERT INTO profesor_materia (id_profesor, id_materia) VALUES (?, ?)";
                        psRelacion = cn.prepareStatement(sqlRelacion);
                        psRelacion.setInt(1, idProfesor);
                        psRelacion.setInt(2, idMateria);
                        psRelacion.executeUpdate();
                        psRelacion.close();

                        idsMateriasVinculadas.add(idMateria);
                    }
                }
            }

            cn.commit(); 
            return filasAfectadas > 0;

        } catch (SQLException e) {
            if (cn != null) {
                try { cn.rollback(); } catch (SQLException ex) { ex.printStackTrace(); }
            }
            throw e;
        } finally {
            if (rsMateriaKey != null) rsMateriaKey.close();
            if (rsMateriaCheck != null) rsMateriaCheck.close();
            if (psRelacion != null) psRelacion.close();
            if (psMateriaInsert != null) psMateriaInsert.close();
            if (psMateriaCheck != null) psMateriaCheck.close();
            if (psDeleteRelaciones != null) psDeleteRelaciones.close();
            if (psProfesor != null) psProfesor.close();
            if (cn != null) cn.close();
        }
    }

    // --- OTROS MÉTODOS DEL CATÁLOGO ---

    // CORREGIDO: Se reemplaza || por la función CONCAT() nativa de MySQL
    public List<Map<String, Object>> listarCarreras() throws SQLException {
        String sql = "SELECT c.id_carrera, CONCAT(e.siglas, ' - ', c.nombre) AS nombre "
                + "FROM carreras c INNER JOIN escuelas e ON e.id_escuela = c.id_escuela "
                + "ORDER BY e.siglas, c.nombre";
        return consultar(sql);
    }

    public List<Map<String, Object>> listarApuntesDestacados() throws SQLException {
        String sql = "SELECT a.id_apunte, a.titulo, a.descripcion, a.archivo_url, m.nombre AS materia, a.descargas "
                + "FROM apuntes a LEFT JOIN materias m ON m.id_materia = a.id_materia "
                + "WHERE a.destacado = 1 ORDER BY a.creado_en DESC";
        return consultar(sql);
    }

    public List<Map<String, Object>> listarTramites() throws SQLException {
        String sql = "SELECT t.id_tramite, t.titulo, t.departamento, t.categoria, t.descripcion, "
                + "COUNT(ct.id_comentario) AS comentarios, t.actualizado_en "
                + "FROM tramites t LEFT JOIN comentarios_tramite ct ON ct.id_tramite = t.id_tramite "
                + "GROUP BY t.id_tramite, t.titulo, t.departamento, t.categoria, t.descripcion, t.actualizado_en "
                + "ORDER BY t.titulo";
        return consultar(sql);
    }

   

    // CORREGIDO: Se reemplaza || por la función CONCAT() nativa de MySQL
    public List<Map<String, Object>> listarMarketplace() throws SQLException {
        String sql = "SELECT mi.id_item, mi.titulo, mi.descripcion, mi.precio, mi.estado, mi.creado_en, "
                + "COALESCE(CONCAT(u.nombres, ' ', u.apellido_paterno), 'Invitado') AS vendedor "
                + "FROM marketplace_items mi LEFT JOIN usuarios u ON u.id_usuario = mi.id_usuario "
                + "ORDER BY mi.creado_en DESC";
        return consultar(sql);
    }

    public void crearMarketplace(Integer idUsuario, String titulo, String descripcion, String precio) throws SQLException {
        String sql = "INSERT INTO marketplace_items (id_usuario, titulo, descripcion, precio) VALUES (?, ?, ?, ?)";
        Double valor = precio == null || precio.trim().isEmpty() ? null : Double.valueOf(precio);
        ejecutar(sql, idUsuario, titulo, descripcion, valor);
    }

    // --- MÉTODOS DE APOYO INTERNOS ---

    private List<Map<String, Object>> consultar(String sql, Object... params) throws SQLException {
        try (Connection cn = Database.getConnection();
             PreparedStatement ps = cn.prepareStatement(sql)) {
            bind(ps, params);
            try (ResultSet rs = ps.executeQuery()) {
                return DbRows.list(rs);
            }
        }
    }

    private void ejecutar(String sql, Object... params) throws SQLException {
        try (Connection cn = Database.getConnection();
             PreparedStatement ps = cn.prepareStatement(sql)) {
            bind(ps, params);
            ps.executeUpdate();
        }
    }

    private void bind(PreparedStatement ps, Object... params) throws SQLException {
        for (int i = 0; i < params.length; i++) {
            ps.setObject(i + 1, params[i]);
        }
    }
}