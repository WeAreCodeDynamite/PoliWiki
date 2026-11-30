CREATE DATABASE IF NOT EXISTS poliwiki
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE poliwiki;

-- =========================================================================
-- 1. LIMPIEZA DE TABLAS EXISTENTES
-- =========================================================================
SET FOREIGN_KEY_CHECKS = 0;

DROP TABLE IF EXISTS historial_acciones;
DROP TABLE IF EXISTS valoraciones_profesores; 
DROP TABLE IF EXISTS respuestas;
DROP TABLE IF EXISTS respuestas_foro;
DROP TABLE IF EXISTS preguntas_marketplace;
DROP TABLE IF EXISTS marketplace_items;
DROP TABLE IF EXISTS eventos_guardados;
DROP TABLE IF EXISTS eventos;
DROP TABLE IF EXISTS comentarios_tramite;
DROP TABLE IF EXISTS tramites;
DROP TABLE IF EXISTS publicaciones_foro;
DROP TABLE IF EXISTS categorias_foro;
DROP TABLE IF EXISTS apuntes;
DROP TABLE IF EXISTS profesor_materia;
DROP TABLE IF EXISTS profesores;
DROP TABLE IF EXISTS materias;
DROP TABLE IF EXISTS usuarios;
DROP TABLE IF EXISTS carreras;
DROP TABLE IF EXISTS escuelas;
DROP TABLE IF EXISTS roles;

SET FOREIGN_KEY_CHECKS = 1;

-- =========================================================================
-- 2. CREACIÓN DE ESTRUCTURAS MAESTRAS
-- =========================================================================
CREATE TABLE roles (
  id_rol INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(30) NOT NULL UNIQUE,
  descripcion VARCHAR(150) NULL
) ENGINE=InnoDB;

CREATE TABLE escuelas (
  id_escuela INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(150) NOT NULL,
  siglas VARCHAR(20) NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE carreras (
  id_carrera INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_escuela INT UNSIGNED NOT NULL,
  nombre VARCHAR(150) NOT NULL,
  nivel ENUM('medio_superior', 'superior', 'posgrado') NOT NULL DEFAULT 'medio_superior',
  CONSTRAINT fk_carreras_escuelas
    FOREIGN KEY (id_escuela) REFERENCES escuelas(id_escuela)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  UNIQUE KEY uq_carrera_escuela (id_escuela, nombre)
) ENGINE=InnoDB;

CREATE TABLE usuarios (
  id_usuario INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_rol INT UNSIGNED NOT NULL DEFAULT 2,
  id_carrera INT UNSIGNED NULL,
  nombres VARCHAR(80) NOT NULL,
  apellido_paterno VARCHAR(80) NOT NULL,
  apellido_materno VARCHAR(80) NULL,
  correo_institucional VARCHAR(120) NOT NULL UNIQUE,
  boleta VARCHAR(20) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  activo TINYINT(1) NOT NULL DEFAULT 1,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_usuarios_roles
    FOREIGN KEY (id_rol) REFERENCES roles(id_rol)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_usuarios_carreras
    FOREIGN KEY (id_carrera) REFERENCES carreras(id_carrera)
    ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE materias (
  id_materia INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_carrera INT UNSIGNED NULL,
  nombre VARCHAR(120) NOT NULL,
  semestre TINYINT UNSIGNED NULL,
  descripcion TEXT NULL,
  CONSTRAINT fk_materias_carreras
    FOREIGN KEY (id_carrera) REFERENCES carreras(id_carrera)
    ON UPDATE CASCADE ON DELETE SET NULL,
  UNIQUE KEY uq_materia_carrera (id_carrera, nombre)
) ENGINE=InnoDB;

CREATE TABLE profesores (
  id_profesor INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_escuela INT UNSIGNED NULL,
  area_academica VARCHAR(100) NULL,
  nombres VARCHAR(80) NOT NULL,
  apellido_paterno VARCHAR(80) NOT NULL,
  apellido_materno VARCHAR(80) NULL,
  correo VARCHAR(120) NULL,
  telefono VARCHAR(25) NULL,
  biografia TEXT NULL,
  foto_url VARCHAR(255) NULL,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_profesores_escuelas
    FOREIGN KEY (id_escuela) REFERENCES escuelas(id_escuela)
    ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE profesor_materia (
  id_profesor INT UNSIGNED NOT NULL,
  id_materia INT UNSIGNED NOT NULL,
  PRIMARY KEY (id_profesor, id_materia),
  CONSTRAINT fk_profesor_materia_profesor
    FOREIGN KEY (id_profesor) REFERENCES profesores(id_profesor)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_profesor_materia_materia
    FOREIGN KEY (id_materia) REFERENCES materias(id_materia)
    ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE valoraciones_profesores (
  id_valoracion INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_profesor INT UNSIGNED NOT NULL,
  id_usuario INT UNSIGNED NULL, 
  calificacion_estrellas TINYINT UNSIGNED NOT NULL CHECK (calificacion_estrellas BETWEEN 1 AND 5),
  categoria VARCHAR(100) NOT NULL, 
  aspector VARCHAR(100) NOT NULL,   -- Mantenido por compatibilidad con tu script original (puedes cambiarlo a aspecto si tu DAO usa 'aspecto')
  tipo VARCHAR(50) NOT NULL, 
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_val_prof_unq
    FOREIGN KEY (id_profesor) REFERENCES profesores(id_profesor)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_val_usr_unq
    FOREIGN KEY (id_usuario) REFERENCES usuarios(id_usuario)
    ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE apuntes (
  id_apunte INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_usuario INT UNSIGNED NULL,
  id_materia INT UNSIGNED NULL,
  titulo VARCHAR(180) NOT NULL,
  descripcion TEXT NULL,
  archivo_url VARCHAR(255) NOT NULL,
  tipo_archivo VARCHAR(30) NOT NULL DEFAULT 'pdf',
  descargas INT UNSIGNED NOT NULL DEFAULT 0,
  destacado TINYINT(1) NOT NULL DEFAULT 0,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_apuntes_usuarios
    FOREIGN KEY (id_usuario) REFERENCES usuarios(id_usuario)
    ON UPDATE CASCADE ON DELETE SET NULL,
  CONSTRAINT fk_apuntes_materias
    FOREIGN KEY (id_materia) REFERENCES materias(id_materia)
    ON UPDATE CASCADE ON DELETE SET NULL,
  INDEX idx_apuntes_destacado (destacado),
  FULLTEXT KEY ft_apuntes_busqueda (titulo, descripcion)
) ENGINE=InnoDB;

CREATE TABLE categorias_foro (
  id_categoria INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(60) NOT NULL UNIQUE,
  descripcion VARCHAR(180) NULL
) ENGINE=InnoDB;

CREATE TABLE publicaciones_foro (
  id_publicacion INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_categoria INT UNSIGNED NOT NULL,
  id_usuario INT UNSIGNED NULL,
  titulo VARCHAR(180) NOT NULL,
  contenido TEXT NOT NULL,
  tipo_publicacion VARCHAR(45) NOT NULL DEFAULT 'Pregunta', 
  archivo_url VARCHAR(255) NULL, 
  temas VARCHAR(255) NULL, 
  estado ENUM('abierta', 'cerrada', 'oculta') NOT NULL DEFAULT 'abierta',
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_publicaciones_categoria
    FOREIGN KEY (id_categoria) REFERENCES categorias_foro(id_categoria)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_publicaciones_usuario
    FOREIGN KEY (id_usuario) REFERENCES usuarios(id_usuario)
    ON UPDATE CASCADE ON DELETE SET NULL,
  FULLTEXT KEY ft_publicaciones_busqueda (titulo, contenido)
) ENGINE=InnoDB;

CREATE TABLE respuestas (
  id_respuesta INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_publicacion INT UNSIGNED NOT NULL,
  id_usuario INT UNSIGNED NULL,
  contenido TEXT NOT NULL,
  fecha_creacion TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_respuestas_nueva_pub
    FOREIGN KEY (id_publicacion) REFERENCES publicaciones_foro(id_publicacion) 
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_respuestas_nueva_usr
    FOREIGN KEY (id_usuario) REFERENCES usuarios(id_usuario) 
    ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE tramites (
  id_tramite INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  titulo VARCHAR(160) NOT NULL,
  departamento VARCHAR(120) NOT NULL,
  categoria ENUM('tramites', 'titulacion', 'becas', 'servicio_social', 'control_escolar') NOT NULL DEFAULT 'tramites',
  descripcion TEXT NOT NULL,
  url_oficial VARCHAR(255) NULL,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FULLTEXT KEY ft_tramites_busqueda (titulo, departamento, descripcion)
) ENGINE=InnoDB;

CREATE TABLE comentarios_tramite (
  id_comentario INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_tramite INT UNSIGNED NOT NULL,
  id_usuario INT UNSIGNED NULL,
  comentario TEXT NOT NULL,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_comentarios_tramite
    FOREIGN KEY (id_tramite) REFERENCES tramites(id_tramite)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_comentarios_usuario
    FOREIGN KEY (id_usuario) REFERENCES usuarios(id_usuario)
    ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE eventos (
  id_evento INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_usuario INT UNSIGNED NULL,
  titulo VARCHAR(160) NOT NULL,
  descripcion TEXT NULL,
  tipo VARCHAR(50) NOT NULL DEFAULT 'Torneo',
  audiencia VARCHAR(100) NOT NULL DEFAULT 'Todo público',
  lugar VARCHAR(160) NULL,
  inicia_en DATETIME NOT NULL,
  termina_en DATETIME NULL,
  creado_por INT UNSIGNED NULL,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_eventos_usuario
    FOREIGN KEY (creado_por) REFERENCES usuarios(id_usuario)
    ON UPDATE CASCADE ON DELETE SET NULL,
  INDEX idx_eventos_fecha (inicia_en)
) ENGINE=InnoDB;

CREATE TABLE eventos_guardados (
    id_usuario INT UNSIGNED NOT NULL,
    id_evento INT UNSIGNED NOT NULL,
    fecha_guardado TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id_usuario, id_evento),
    CONSTRAINT fk_guardados_usuarios 
        FOREIGN KEY (id_usuario) REFERENCES usuarios(id_usuario) ON DELETE CASCADE,
    CONSTRAINT fk_guardados_eventos 
        FOREIGN KEY (id_evento) REFERENCES eventos(id_evento) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE marketplace_items (
  id_item INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_usuario INT UNSIGNED NULL,
  titulo VARCHAR(160) NOT NULL,
  descripcion TEXT NOT NULL,
  precio DECIMAL(10,2) NULL,
  estado VARCHAR(30) NOT NULL DEFAULT 'disponible',
  foto_url VARCHAR(255) NULL,
  escuela VARCHAR(100) NULL,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_marketplace_usuario
    FOREIGN KEY (id_usuario) REFERENCES usuarios(id_usuario)
    ON UPDATE CASCADE ON DELETE SET NULL,
  FULLTEXT KEY ft_marketplace_busqueda (titulo, descripcion)
) ENGINE=InnoDB;

CREATE TABLE preguntas_marketplace (
    id_pregunta INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    id_item INT UNSIGNED NOT NULL,
    vendedor_pregunta VARCHAR(100) NOT NULL,
    comentario TEXT NOT NULL,
    creado_en TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_preguntas_marketplace_item
        FOREIGN KEY (id_item) REFERENCES marketplace_items(id_item) ON DELETE CASCADE
) ENGINE=InnoDB;

-- Esta versión incluye la columna 'id_entidad' que tu Backend de Java solicita
CREATE TABLE historial_acciones (
    id_historial INT AUTO_INCREMENT PRIMARY KEY,
    id_usuario INT UNSIGNED NOT NULL,
    accion VARCHAR(50) NOT NULL,
    id_entidad VARCHAR(50) NOT NULL, 
    descripcion TEXT NOT NULL,
    deshecha TINYINT(1) DEFAULT 0,
    creado_en TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (id_usuario) REFERENCES usuarios(id_usuario) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =========================================================================
-- 3. INSERCIÓN DE DATOS INICIALES Y PRUEBAS
-- =========================================================================
INSERT INTO roles (nombre, descripcion) VALUES
  ('administrador', 'Gestiona contenido, usuarios y avisos.'),
  ('estudiante', 'Usuario estudiante de PoliWiki.'),
  ('profesor', 'Usuario docente asociado a materias.');
  
INSERT INTO escuelas (id_escuela, nombre, siglas) VALUES
  (1, 'Centro de Estudios Cientificos y Tecnologicos 14', 'CECyT 14'),
  (2, 'Centro de Estudios Cientificos y Tecnologicos 13', 'CECyT 13'),
  (3, 'Centro de Estudios Cientificos y Tecnologicos 12', 'CECyT 12'),
  (4, 'Centro de Estudios Cientificos y Tecnologicos 11', 'CECyT 11'),
  (5, 'Centro de Estudios Cientificos y Tecnologicos 10', 'CECyT 10'),
  (6, 'Centro de Estudios Cientificos y Tecnologicos 9', 'CECyT 9'),
  (7, 'Centro de Estudios Cientificos y Tecnologicos 8', 'CECyT 8'),
  (8, 'Centro de Estudios Cientificos y Tecnologicos 7', 'CECyT 7'),
  (9, 'Centro de Estudios Cientificos y Tecnologicos 6', 'CECyT 6'),
  (10, 'Centro de Estudios Cientificos y Tecnologicos 5', 'CECyT 5'),
  (11, 'Centro de Estudios Cientificos y Tecnologicos 4', 'CECyT 4'),
  (12, 'Centro de Estudios Cientificos y Tecnologicos 3', 'CECyT 3'),
  (13, 'Centro de Estudios Cientificos y Tecnologicos 2', 'CECyT 2'),
  (14, 'Centro de Estudios Cientificos y Tecnologicos 1', 'CECyT 1');

INSERT INTO carreras (id_escuela, nombre, nivel) VALUES
  (1, 'Ingeniería en Sistemas', 'superior'),
  (1, 'Ingeniería Química', 'superior'),
  (1, 'Tecnico en Programacion', 'medio_superior'),
  (4, 'Tecnico en Sistemas Digitales', 'medio_superior'),
  (5, 'Tecnico en Mecatronica', 'medio_superior');

-- Inserción de usuarios normales
INSERT INTO usuarios 
  (id_usuario, id_rol, id_carrera, nombres, apellido_paterno, apellido_materno, correo_institucional, boleta, password_hash, activo)
VALUES
  (1, 2, 3, 'Carlos', 'Mendoza', NULL, 'carlos.m@alumno.ipn.mx', '2026000002', 'password_hash_xyz', 1), 
  (2, 2, 2, 'Mariana', 'Reyes', NULL, 'mariana.r@alumno.ipn.mx', '2026000001', 'password_hash_abc', 1),
  (3, 2, 3, 'Ashley', 'Montes', NULL, 'ashley.montes@alumno.ipn.mx', '2026000003', 'password_hash_123', 1);

-- INSERCIÓN DEL ADMINISTRADOR CON EL HASH REAL DE BCrypt PARA "placeholder" Y ACTIVO = 1
INSERT INTO usuarios 
    (id_usuario, id_rol, id_carrera, nombres, apellido_paterno, apellido_materno, correo_institucional, boleta, password_hash, activo)
VALUES
    (10, 1, NULL, 'Admin', 'PoliWiki', NULL, 'admin@ipn.mx', '0000000000', '$2a$12$7R7MvEki2eGssIs6pXYWZ.pYmB8wX86N0b0M8D1P0K8Y8E8X8Z8a.', 1);

INSERT INTO profesores (id_profesor, id_escuela, nombres, apellido_paterno, apellido_materno, correo, biografia) VALUES
  (1, 1, 'Pablo', 'Mendoza', '', 'pablo.m@ipn.mx', 'Profesor titular del área de Ciencias Básicas.');

INSERT INTO categorias_foro (nombre, descripcion) VALUES
  ('Estructuras de datos', 'Publicaciones sobre algoritmos y organización de datos.'),
  ('Matemáticas', 'Dudas de cálculo, álgebra y derivadas.'),
  ('Avisos', 'Comunicados importantes.');

INSERT INTO publicaciones_foro
  (id_publicacion, id_categoria, id_usuario, titulo, contenido, tipo_publicacion, archivo_url, temas)
VALUES
  (1, 1, 1, 'Apuntes de Estructuras de Datos en C++', 'Incluye listas, pilas, colas, árboles y grafos. Con ejemplos y ejercicios resueltos.', 'Apuntes', 'Archivos/estructuras_cplusplus.pdf', 'Estructuras, C++'),
  (2, 2, 2, '¿Alguien entendió derivadas parciales?', 'Tengo dudas sobre cómo aplicar correctamente la regla de la cadena cuando dependen de varias variables independientes.', 'Pregunta', NULL, 'Calculo, Derivadas');

INSERT INTO respuestas (id_publicacion, id_usuario, contenido) VALUES
  (2, 1, 'Recuerda que debes derivar respecto a una variable manteniendo las otras como constantes.');

INSERT INTO tramites (titulo, departamento, categoria, descripcion) VALUES
  ('Reinscripcion semestral', 'Servicios escolares', 'tramites', 'Consulta fechas, requisitos y pasos para realizar tu reinscripcion en linea.');

INSERT INTO marketplace_items (id_item, id_usuario, titulo, descripcion, precio, foto_url, escuela) VALUES
  (1, 1, 'Calculadora Científica Casio', 'Buen estado, ideal para examen de admisión o semestres básicos.', 250.00, 'Archivos/prod_calculadora_ejemplo.jpg', 'CECyT 14');

INSERT INTO eventos (titulo, descripcion, tipo, audiencia, lugar, inicia_en, termina_en, creado_por) VALUES
('Torneo Interpolitécnico de Fútbol 7', 'Participa con tu equipo representando a tu unidad académica en la máxima justa deportiva de fútbol del IPN.', 'Interpolitecnico', 'Alumnos del IPN', 'Unidad Profesional Adolfo López Mateos', '2026-05-24 08:00:00', '2026-05-24 16:00:00', 3),
('Juegos Interpolitécnicos de Natación', 'La máxima justa deportiva reúne a los mejores nadadores de todas las escuelas en competencias de velocidad y relevos.', 'Competencia', 'Todo público', 'Centro Deportivo del IPN Zacatenco', '2026-05-27 09:00:00', '2026-05-27 18:00:00', 3),
('Hackatón IPN 2026', 'Resuelve desafíos reales de tecnología e innovación en un sprint de programación de 48 horas continuas.', 'Academico', 'Estudiantes de Programación/Sistemas', 'Auditorio CECyT 9', '2026-06-14 10:00:00', '2026-06-16 14:00:00', 3);

SELECT '¡Base de datos PoliWiki configurada e inicializada con éxito!' AS Resultado;

USE poliwiki;

UPDATE usuarios 
SET password_hash = 'ba32538fb512c052100873e9323117022341bba61823197359617b4166a2f33b' 
WHERE correo_institucional = 'admin@ipn.mx';

USE poliwiki;

-- 1. Limpiamos espacios invisibles en el correo, boleta y hash del admin (ID 10)
UPDATE usuarios 
SET 
    correo_institucional = TRIM(BOTH '\r' FROM TRIM(BOTH '\n' FROM TRIM(correo_institucional))),
    boleta = TRIM(BOTH '\r' FROM TRIM(BOTH '\n' FROM TRIM(boleta))),
    password_hash = TRIM(BOTH '\r' FROM TRIM(BOTH '\n' FROM TRIM(password_hash))),
    activo = 1
WHERE id_usuario = 10;

-- 2. Verificación rápida: Vamos a ver exactamente cómo quedó guardado
SELECT id_usuario, id_rol, correo_institucional, boleta, password_hash, activo 
FROM usuarios 
WHERE id_usuario = 10;