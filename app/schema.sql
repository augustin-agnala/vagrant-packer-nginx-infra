-- Schéma de démonstration (l'application du projet n'est pas publiée ici).
CREATE TABLE IF NOT EXISTS visits (
    id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    node       VARCHAR(32)  NOT NULL,
    visited_at TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
