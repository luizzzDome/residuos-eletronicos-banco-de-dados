-- =====================================================================
-- A3 - Banco de Dados | Universidade Anhembi Morumbi
-- Tema: Economia Circular de Resíduos Eletrônicos
-- Aluno: Luiz Felipe Domenico
-- SGBD: MySQL (administrado pelo phpMyAdmin)
--
-- Conteúdo deste arquivo:
--   1. Criação do banco de dados
--   2. Criação das tabelas e constraints
--   3. Índices
--   4. Views
--   5. Triggers
--   6. Stored procedure
--   7. Dados de teste (fictícios)
--   8. Consultas para relatórios (indicadores)
--   9. Testes dos triggers e da procedure
--  10. Plano de acesso (proposta)
--
-- Como executar:
--   - Em um servidor onde você pode criar bancos, execute o arquivo inteiro.
--   - Em servidor compartilhado sem essa permissão (como o da disciplina),
--     selecione antes o banco que já existe e execute a partir da seção 2
--     (sem as linhas CREATE DATABASE e USE da seção 1).
--   - As seções 8, 9 e 10 podem ser executadas separadamente, um comando
--     por vez.
-- =====================================================================


-- =====================================================================
-- 1. CRIAÇÃO DO BANCO DE DADOS
-- =====================================================================
CREATE DATABASE IF NOT EXISTS residuos_eletronicos
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE residuos_eletronicos;


-- =====================================================================
-- 2. TABELAS E CONSTRAINTS
-- =====================================================================

-- Tabelas independentes
CREATE TABLE Gerador (
  id_gerador INT AUTO_INCREMENT PRIMARY KEY,
  nome VARCHAR(100) NOT NULL,
  tipo ENUM('PF','PJ') NOT NULL,
  cpf_cnpj VARCHAR(18) NOT NULL UNIQUE,
  telefone VARCHAR(20),
  email VARCHAR(100)
) ENGINE=InnoDB;

CREATE TABLE Ponto_coleta (
  id_ponto INT AUTO_INCREMENT PRIMARY KEY,
  nome VARCHAR(100) NOT NULL,
  endereco VARCHAR(150) NOT NULL,
  cidade VARCHAR(80) NOT NULL,
  horario_funcionamento VARCHAR(60)
) ENGINE=InnoDB;

CREATE TABLE Tipo_equipamento (
  id_tipo INT AUTO_INCREMENT PRIMARY KEY,
  nome VARCHAR(60) NOT NULL UNIQUE,
  descricao VARCHAR(200)
) ENGINE=InnoDB;

CREATE TABLE Componente (
  id_componente INT AUTO_INCREMENT PRIMARY KEY,
  nome VARCHAR(60) NOT NULL UNIQUE,
  perigoso BOOLEAN NOT NULL DEFAULT 0
) ENGINE=InnoDB;

CREATE TABLE Material (
  id_material INT AUTO_INCREMENT PRIMARY KEY,
  nome VARCHAR(60) NOT NULL UNIQUE,
  perigoso BOOLEAN NOT NULL DEFAULT 0
) ENGINE=InnoDB;

CREATE TABLE Destino (
  id_destino INT AUTO_INCREMENT PRIMARY KEY,
  nome VARCHAR(40) NOT NULL UNIQUE,
  descricao VARCHAR(200)
) ENGINE=InnoDB;

CREATE TABLE Empresa_recicladora (
  id_empresa INT AUTO_INCREMENT PRIMARY KEY,
  nome VARCHAR(100) NOT NULL,
  cnpj VARCHAR(18) NOT NULL UNIQUE,
  cidade VARCHAR(80),
  telefone VARCHAR(20)
) ENGINE=InnoDB;

-- Tabelas com chave estrangeira
CREATE TABLE Coleta (
  id_coleta INT AUTO_INCREMENT PRIMARY KEY,
  data DATE NOT NULL,
  id_gerador INT NOT NULL,
  id_ponto INT NOT NULL,
  FOREIGN KEY (id_gerador) REFERENCES Gerador(id_gerador) ON DELETE RESTRICT,
  FOREIGN KEY (id_ponto) REFERENCES Ponto_coleta(id_ponto) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE Remessa (
  id_remessa INT AUTO_INCREMENT PRIMARY KEY,
  id_ponto INT NOT NULL,
  id_empresa INT NOT NULL,
  data_envio DATE NOT NULL,
  data_recebimento DATE NULL,
  status ENUM('em preparação','em transporte','recebida') NOT NULL,
  FOREIGN KEY (id_ponto) REFERENCES Ponto_coleta(id_ponto) ON DELETE RESTRICT,
  FOREIGN KEY (id_empresa) REFERENCES Empresa_recicladora(id_empresa) ON DELETE RESTRICT,
  CHECK (data_recebimento IS NULL OR status = 'recebida')
) ENGINE=InnoDB;

CREATE TABLE Item_coletado (
  id_item INT AUTO_INCREMENT PRIMARY KEY,
  id_coleta INT NOT NULL,
  id_tipo INT NOT NULL,
  id_destino INT NOT NULL,
  id_remessa INT NULL,
  quantidade INT NOT NULL CHECK (quantidade > 0),
  peso_kg DECIMAL(10,2) NOT NULL CHECK (peso_kg > 0),
  condicao VARCHAR(30),
  FOREIGN KEY (id_coleta) REFERENCES Coleta(id_coleta) ON DELETE RESTRICT,
  FOREIGN KEY (id_tipo) REFERENCES Tipo_equipamento(id_tipo) ON DELETE RESTRICT,
  FOREIGN KEY (id_destino) REFERENCES Destino(id_destino) ON DELETE RESTRICT,
  FOREIGN KEY (id_remessa) REFERENCES Remessa(id_remessa) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- Tabelas de ligação (N:N)
CREATE TABLE Equipamento_Componente (
  id_tipo INT NOT NULL,
  id_componente INT NOT NULL,
  PRIMARY KEY (id_tipo, id_componente),
  FOREIGN KEY (id_tipo) REFERENCES Tipo_equipamento(id_tipo) ON DELETE RESTRICT,
  FOREIGN KEY (id_componente) REFERENCES Componente(id_componente) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE Componente_Material (
  id_componente INT NOT NULL,
  id_material INT NOT NULL,
  percentual DECIMAL(5,2) NULL CHECK (percentual BETWEEN 0 AND 100),
  PRIMARY KEY (id_componente, id_material),
  FOREIGN KEY (id_componente) REFERENCES Componente(id_componente) ON DELETE RESTRICT,
  FOREIGN KEY (id_material) REFERENCES Material(id_material) ON DELETE RESTRICT
) ENGINE=InnoDB;


-- =====================================================================
-- 3. ÍNDICES
-- (as chaves estrangeiras já recebem índice automático no InnoDB)
-- =====================================================================
CREATE INDEX idx_coleta_data ON Coleta (data);
CREATE INDEX idx_remessa_status ON Remessa (status);
CREATE INDEX idx_remessa_data_envio ON Remessa (data_envio);


-- =====================================================================
-- 4. VIEWS
-- =====================================================================

-- Peso total de cada remessa (calculado, para respeitar a 3ª FN)
CREATE VIEW vw_peso_remessa AS
SELECT r.id_remessa, e.nome AS empresa, r.status,
       COUNT(i.id_item) AS itens,
       COALESCE(SUM(i.peso_kg), 0) AS peso_total_kg
FROM Remessa r
JOIN Empresa_recicladora e ON e.id_empresa = r.id_empresa
LEFT JOIN Item_coletado i ON i.id_remessa = r.id_remessa
GROUP BY r.id_remessa, e.nome, r.status;

-- Indicador de reciclagem por destino
CREATE VIEW vw_indicador_destino AS
SELECT d.nome AS destino,
       SUM(i.peso_kg) AS total_kg,
       ROUND(SUM(i.peso_kg) * 100 / (SELECT SUM(peso_kg) FROM Item_coletado), 2) AS percentual
FROM Destino d
JOIN Item_coletado i ON i.id_destino = d.id_destino
GROUP BY d.id_destino, d.nome;


-- =====================================================================
-- 5. TRIGGERS
-- =====================================================================
DELIMITER $$

-- Somente itens com destino 'Reciclagem' podem pertencer a uma remessa
CREATE TRIGGER trg_item_remessa_bi
BEFORE INSERT ON Item_coletado
FOR EACH ROW
BEGIN
  DECLARE v_destino VARCHAR(40);
  IF NEW.id_remessa IS NOT NULL THEN
    SELECT nome INTO v_destino FROM Destino WHERE id_destino = NEW.id_destino;
    IF v_destino <> 'Reciclagem' THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Somente itens com destino Reciclagem podem pertencer a uma remessa';
    END IF;
  END IF;
END$$

-- Remessa já recebida não pode voltar a outro status
CREATE TRIGGER trg_remessa_status_bu
BEFORE UPDATE ON Remessa
FOR EACH ROW
BEGIN
  IF OLD.status = 'recebida' AND NEW.status <> 'recebida' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Remessa ja recebida nao pode voltar a outro status';
  END IF;
END$$

DELIMITER ;


-- =====================================================================
-- 6. STORED PROCEDURE (com transação)
-- =====================================================================
DELIMITER $$

CREATE PROCEDURE sp_receber_remessa(IN p_id INT)
BEGIN
  DECLARE v_status VARCHAR(20) DEFAULT NULL;
  SELECT status INTO v_status FROM Remessa WHERE id_remessa = p_id;
  IF v_status IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Remessa nao encontrada';
  ELSEIF v_status <> 'em transporte' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Somente remessas em transporte podem ser recebidas';
  ELSE
    START TRANSACTION;
    UPDATE Remessa
       SET status = 'recebida', data_recebimento = CURDATE()
     WHERE id_remessa = p_id;
    COMMIT;
  END IF;
END$$

DELIMITER ;


-- =====================================================================
-- 7. DADOS DE TESTE (fictícios)
-- =====================================================================

INSERT INTO Destino (id_destino, nome, descricao) VALUES
(1, 'Reutilização', 'Equipamento recondicionado e devolvido ao uso'),
(2, 'Reciclagem', 'Enviado à recicladora para recuperar materiais'),
(3, 'Descarte final', 'Rejeito sem possibilidade de aproveitamento');

INSERT INTO Gerador (id_gerador, nome, tipo, cpf_cnpj, telefone, email) VALUES
(1, 'Maria Silva', 'PF', '123.456.789-09', '(11) 91111-1111', 'maria.silva@email.com'),
(2, 'João Pereira', 'PF', '987.654.321-00', '(11) 92222-2222', 'joao.pereira@email.com'),
(3, 'TechSolutions Ltda', 'PJ', '11.222.333/0001-81', '(11) 3333-3333', 'contato@techsolutions.com'),
(4, 'Escola Municipal Aurora', 'PJ', '22.333.444/0001-52', '(11) 3444-4444', 'secretaria@aurora.edu.br'),
(5, 'Ana Costa', 'PF', '111.222.333-96', '(11) 95555-5555', 'ana.costa@email.com');

INSERT INTO Ponto_coleta (id_ponto, nome, endereco, cidade, horario_funcionamento) VALUES
(1, 'Ponto Verde Centro', 'Rua das Palmeiras, 100', 'São Paulo', 'Seg a Sex, 8h às 17h'),
(2, 'EcoPonto Zona Sul', 'Av. das Flores, 250', 'São Paulo', 'Seg a Sáb, 9h às 16h'),
(3, 'Coleta Eletrônica Zona Leste', 'Rua do Reciclo, 75', 'São Paulo', 'Seg a Sex, 8h às 18h');

INSERT INTO Tipo_equipamento (id_tipo, nome, descricao) VALUES
(1, 'Celular', 'Telefones celulares e smartphones'),
(2, 'Notebook', 'Computadores portáteis'),
(3, 'Bateria', 'Baterias recarregáveis avulsas'),
(4, 'Televisão', 'Televisores de diversos tipos'),
(5, 'Monitor', 'Monitores de computador');

INSERT INTO Componente (id_componente, nome, perigoso) VALUES
(1, 'Placa de circuito', 0),
(2, 'Bateria de íon-lítio', 1),
(3, 'Tela', 0),
(4, 'Carcaça plástica', 0);

INSERT INTO Material (id_material, nome, perigoso) VALUES
(1, 'Cobre', 0),
(2, 'Ouro', 0),
(3, 'Lítio', 1),
(4, 'Plástico', 0),
(5, 'Vidro', 0);

INSERT INTO Empresa_recicladora (id_empresa, nome, cnpj, cidade, telefone) VALUES
(1, 'RecicloTech Ambiental', '33.444.555/0001-66', 'São Paulo', '(11) 3666-6666'),
(2, 'Verde Eletrônicos Ltda', '44.555.666/0001-77', 'Guarulhos', '(11) 3777-7777');

INSERT INTO Equipamento_Componente (id_tipo, id_componente) VALUES
(1,1),(1,2),(1,3),(1,4),
(2,1),(2,2),(2,3),(2,4),
(3,2),
(4,1),(4,3),(4,4),
(5,1),(5,3),(5,4);

INSERT INTO Componente_Material (id_componente, id_material, percentual) VALUES
(1, 1, 20.00),
(1, 2, 0.10),
(2, 3, 5.00),
(3, 5, 60.00),
(4, 4, 95.00);

INSERT INTO Coleta (id_coleta, data, id_gerador, id_ponto) VALUES
(1, '2026-10-05', 1, 1),
(2, '2026-10-12', 3, 2),
(3, '2026-10-20', 2, 1),
(4, '2026-11-03', 4, 3),
(5, '2026-11-10', 3, 1),
(6, '2026-11-18', 5, 2);

INSERT INTO Remessa (id_remessa, id_ponto, id_empresa, data_envio, data_recebimento, status) VALUES
(1, 1, 1, '2026-10-25', '2026-10-28', 'recebida'),
(2, 2, 2, '2026-11-20', NULL, 'em transporte'),
(3, 3, 1, '2026-11-22', NULL, 'em preparação'),
(4, 1, 2, '2026-11-26', NULL, 'em preparação');

INSERT INTO Item_coletado (id_item, id_coleta, id_tipo, id_destino, id_remessa, quantidade, peso_kg, condicao) VALUES
(1, 1, 1, 2, 1, 3, 0.60, 'sucata'),
(2, 1, 3, 2, 1, 5, 0.50, 'danificada'),
(3, 2, 2, 2, 2, 10, 22.00, 'usado'),
(4, 2, 5, 1, NULL, 4, 18.00, 'funcionando'),
(5, 3, 4, 2, 1, 1, 15.00, 'quebrada'),
(6, 3, 1, 1, NULL, 2, 0.40, 'funcionando'),
(7, 4, 2, 2, 3, 8, 17.60, 'usado'),
(8, 4, 5, 3, NULL, 2, 9.00, 'queimado'),
(9, 5, 1, 2, 4, 12, 2.40, 'sucata'),
(10, 5, 3, 3, NULL, 6, 0.60, 'estufada'),
(11, 6, 4, 3, NULL, 1, 14.00, 'quebrada'),
(12, 6, 2, 2, 2, 3, 6.60, 'usado');


-- =====================================================================
-- 8. CONSULTAS PARA RELATÓRIOS (indicadores de sustentabilidade)
-- =====================================================================

-- Consulta 1: quilogramas coletados por gerador
SELECT g.nome AS gerador, g.tipo, SUM(i.peso_kg) AS total_kg
FROM Gerador g
JOIN Coleta c ON c.id_gerador = g.id_gerador
JOIN Item_coletado i ON i.id_coleta = c.id_coleta
GROUP BY g.id_gerador, g.nome, g.tipo
ORDER BY total_kg DESC;

-- Consulta 2: tipos de equipamento mais descartados
SELECT t.nome AS equipamento, SUM(i.quantidade) AS unidades, SUM(i.peso_kg) AS total_kg
FROM Tipo_equipamento t
JOIN Item_coletado i ON i.id_tipo = t.id_tipo
GROUP BY t.id_tipo, t.nome
ORDER BY unidades DESC;

-- Consulta 3: percentual reciclado, reutilizado e descartado
SELECT d.nome AS destino,
       SUM(i.peso_kg) AS total_kg,
       ROUND(SUM(i.peso_kg) * 100 / (SELECT SUM(peso_kg) FROM Item_coletado), 2) AS percentual
FROM Destino d
JOIN Item_coletado i ON i.id_destino = d.id_destino
GROUP BY d.id_destino, d.nome
ORDER BY total_kg DESC;

-- Consulta 4: pontos de coleta que mais recebem resíduos
SELECT p.nome AS ponto_coleta,
       COUNT(DISTINCT c.id_coleta) AS coletas,
       SUM(i.peso_kg) AS total_kg
FROM Ponto_coleta p
JOIN Coleta c ON c.id_ponto = p.id_ponto
JOIN Item_coletado i ON i.id_coleta = c.id_coleta
GROUP BY p.id_ponto, p.nome
ORDER BY total_kg DESC;

-- Consulta 5: materiais mais recuperados em um período
SELECT m.nome AS material, SUM(i.quantidade) AS unidades_recicladas
FROM Item_coletado i
JOIN Coleta c ON c.id_coleta = i.id_coleta
JOIN Destino d ON d.id_destino = i.id_destino
JOIN Equipamento_Componente ec ON ec.id_tipo = i.id_tipo
JOIN Componente_Material cm ON cm.id_componente = ec.id_componente
JOIN Material m ON m.id_material = cm.id_material
WHERE d.nome = 'Reciclagem'
  AND c.data BETWEEN '2026-10-01' AND '2026-11-30'
GROUP BY m.id_material, m.nome
ORDER BY unidades_recicladas DESC, m.nome;

-- Consulta 6: remessas concluídas por empresa recicladora
SELECT e.nome AS empresa, COUNT(r.id_remessa) AS remessas_concluidas
FROM Empresa_recicladora e
LEFT JOIN Remessa r ON r.id_empresa = e.id_empresa AND r.status = 'recebida'
GROUP BY e.id_empresa, e.nome
ORDER BY remessas_concluidas DESC;

-- Consultas às views
SELECT * FROM vw_peso_remessa;
SELECT * FROM vw_indicador_destino;


-- =====================================================================
-- 9. TESTES DOS TRIGGERS, DA PROCEDURE E DAS CONSTRAINTS
-- (executar um por vez; os dois primeiros devem retornar ERRO)
-- =====================================================================

-- Teste 1: item de reutilização em remessa -> erro #1644 (trigger)
-- INSERT INTO Item_coletado (id_coleta, id_tipo, id_destino, id_remessa, quantidade, peso_kg, condicao)
-- VALUES (1, 1, 1, 1, 1, 0.20, 'teste');

-- Teste 2: remessa recebida voltando de status -> erro #1644 (trigger)
-- UPDATE Remessa SET status = 'em transporte' WHERE id_remessa = 1;

-- Teste 3: peso negativo -> erro de CHECK
-- INSERT INTO Item_coletado (id_coleta, id_tipo, id_destino, id_remessa, quantidade, peso_kg, condicao)
-- VALUES (1, 1, 1, NULL, 1, -5.00, 'teste_check');

-- Teste 4: procedure com remessa temporária (apagada ao final)
-- INSERT INTO Remessa (id_remessa, id_ponto, id_empresa, data_envio, status)
-- VALUES (5, 1, 2, '2026-11-28', 'em transporte');
-- CALL sp_receber_remessa(5);
-- SELECT * FROM Remessa WHERE id_remessa = 5;
-- DELETE FROM Remessa WHERE id_remessa = 5;


-- =====================================================================
-- 10. PLANO DE ACESSO (proposta de implantação)
-- Requer permissão de administrador do servidor; no servidor da
-- disciplina não foi executado.
-- =====================================================================
-- CREATE USER 'a3_admin'@'localhost' IDENTIFIED BY '<senha forte>';
-- CREATE USER 'a3_operador'@'localhost' IDENTIFIED BY '<senha forte>';
-- CREATE USER 'a3_consulta'@'localhost' IDENTIFIED BY '<senha forte>';
--
-- GRANT ALL PRIVILEGES ON residuos_eletronicos.* TO 'a3_admin'@'localhost';
-- GRANT SELECT, INSERT, UPDATE, EXECUTE ON residuos_eletronicos.* TO 'a3_operador'@'localhost';
-- GRANT SELECT ON residuos_eletronicos.* TO 'a3_consulta'@'localhost';
