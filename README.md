# Economia Circular de Resíduos Eletrônicos – Banco de Dados

Projeto A3 da disciplina de Banco de Dados (Análise e Desenvolvimento de Sistemas – Universidade Anhembi Morumbi).

**Aluno:** Luiz Felipe Domenico
**Tema:** Soluções em Banco de Dados para Sustentabilidade

## Problema

O descarte inadequado de lixo eletrônico gera poluição e desperdiça materiais reaproveitáveis. Falta controle sobre quem gera o resíduo, para onde ele é levado e que destino recebe.

## Solução

Um banco de dados relacional que rastreia cada resíduo eletrônico, da geração ao destino final (reutilização, reciclagem ou descarte), conectando geradores, pontos de coleta e empresas recicladoras por meio da logística reversa. O banco também gera indicadores de sustentabilidade, como a taxa de reciclagem e os materiais recuperados.

## Tecnologias

- MySQL
- phpMyAdmin
- draw.io (modelagem do DER)

## Modelo de dados

O modelo tem 12 tabelas, normalizadas até a 3ª forma normal:

| Grupo | Tabelas |
|---|---|
| Cadastros | `Gerador`, `Ponto_coleta`, `Empresa_recicladora`, `Destino` |
| Equipamentos | `Tipo_equipamento`, `Componente`, `Material` |
| Operação | `Coleta`, `Item_coletado`, `Remessa` |
| Ligação (N:N) | `Equipamento_Componente`, `Componente_Material` |

O diagrama (DER) está em `docs/DER.png`.

## Conteúdo do arquivo SQL

O arquivo `banco_residuos_eletronicos.sql` reúne:

1. Criação do banco de dados
2. Tabelas, chaves primárias e estrangeiras (`ON DELETE RESTRICT`) e constraints (`NOT NULL`, `UNIQUE`, `CHECK`)
3. Índices
4. Views: `vw_peso_remessa` e `vw_indicador_destino`
5. Triggers: `trg_item_remessa_bi` e `trg_remessa_status_bu`
6. Stored procedure com transação: `sp_receber_remessa`
7. Dados de teste (fictícios)
8. Seis consultas para os indicadores
9. Testes dos triggers, da procedure e das constraints
10. Plano de acesso (proposta de implantação)

## Como executar

1. Abra o phpMyAdmin.
2. Em um servidor onde é possível criar bancos, abra a aba **SQL**, cole o conteúdo de `banco_residuos_eletronicos.sql` e clique em **Executar**.
3. Em um servidor compartilhado sem essa permissão, selecione antes um banco existente e execute o arquivo a partir da seção 2, sem as linhas `CREATE DATABASE` e `USE`.
4. Rode as seções de consultas e de testes um comando por vez.

## Indicadores

| Consulta | Pergunta |
|---|---|
| 1 | Quantos quilogramas cada gerador entregou? |
| 2 | Quais tipos de equipamento são mais descartados? |
| 3 | Qual o percentual reciclado, reutilizado e descartado? |
| 4 | Quais pontos de coleta recebem mais resíduos? |
| 5 | Quais materiais foram mais recuperados em um período? |
| 6 | Quantas remessas cada recicladora concluiu? |

## Segurança e administração

- **Integridade:** chaves estrangeiras, constraints e triggers que validam as regras de negócio.
- **Backup:** exportação em SQL pelo phpMyAdmin.
- **Recuperação:** importação do arquivo de backup pela aba Importar.
- **Acesso:** três perfis propostos (administrador, operador e consulta), descritos na seção 10 do arquivo SQL.

## Observação

Todos os dados de teste são fictícios.
