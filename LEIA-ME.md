# Pacote de dados brutos com 50% dos registros com erro

Mesma base fictícia da Nexo Crédito Corporativo S.A., agora com **22.749 erros** distribuídos de forma uniforme: **50,0% dos registros de cada uma das 17 tabelas** têm algum problema (22.558 de 45.112 linhas). Na versão padrão eram 6,8%.

## O que tem aqui

| Pasta/arquivo | Conteúdo |
|---|---|
| `dados_brutos/` | os 17 CSVs com erros (delimitador `;`, utf-8-sig; `clientes_contatos.csv` está em latin-1 de propósito) |
| `banco/nexo_credito_bruto.db` | os mesmos dados no SQLite (colunas em texto, sem chaves; 1ª coluna `linha_csv` = linha no CSV) |
| `banco/nexo_credito_bruto_mysql.sql` | o mesmo banco como script para o MySQL |
| `gabarito/catalogo_inconsistencias.csv` | **a resposta**: onde está cada erro, o valor original e o tratamento sugerido. Consulte só para conferir o seu trabalho. |

## Erros por arquivo

| Arquivo | Linhas | Erros | Linhas com erro |
|---|---|---|---|
| analises_credito.csv | 800 | 407 | 400 (50.0%) |
| antecipacao_recebiveis.csv | 2.258 | 1.129 | 1.129 (50.0%) |
| antecipacoes.csv | 1.000 | 500 | 500 (50.0%) |
| clientes_contatos.csv | 700 | 353 | 350 (50.0%) |
| contratos.csv | 752 | 380 | 376 (50.0%) |
| despesas_operacionais.csv | 2.000 | 1.015 | 1.000 (50.0%) |
| empresas.csv | 550 | 321 | 275 (50.0%) |
| garantias.csv | 1.500 | 751 | 750 (50.0%) |
| historico_status.csv | 5.127 | 2.564 | 2.564 (50.0%) |
| metas_mensais.csv | 120 | 61 | 60 (50.0%) |
| operacoes_credito.csv | 1.000 | 572 | 500 (50.0%) |
| pagamentos.csv | 8.889 | 4.459 | 4.445 (50.0%) |
| parcelas.csv | 11.244 | 5.632 | 5.622 (50.0%) |
| recebiveis.csv | 5.100 | 2.568 | 2.550 (50.0%) |
| receitas_financeiras.csv | 3.455 | 1.728 | 1.728 (50.0%) |
| renegociacoes.csv | 317 | 159 | 159 (50.2%) |
| sacados.csv | 300 | 150 | 150 (50.0%) |

Metade de cada tabela continua correta, de propósito: é preciso aprender a **localizar** o erro, não só corrigir. Em `empresas`, `recebiveis`, `pagamentos` e `antecipacao_recebiveis` as linhas duplicadas anexadas ao final contam como linhas com erro.

## Erros por tipo

| Tipo | Quantidade |
|---|---|
| Formatação incorreta: valor monetário | 8.630 |
| Formatação incorreta: data | 5.318 |
| Formatação incorreta: espaços extras | 3.687 |
| Formatação incorreta: maiúsculas/minúsculas | 2.771 |
| Dado ausente | 631 |
| Inconsistência financeira | 490 |
| Duplicidade | 412 |
| Inconsistência relacional | 304 |
| Formatação incorreta: estado | 230 |
| Inconsistência de status | 174 |
| Inconsistência temporal | 100 |
| Formatação incorreta: cabeçalho | 1 |
| Codificação de arquivo | 1 |

## Como ler os arquivos

```python
import pandas as pd
df = pd.read_csv("dados_brutos/empresas.csv", sep=";", encoding="utf-8-sig")
# clientes_contatos.csv: use encoding="latin-1"
```
Ou, pelo banco: `sqlite3.connect("banco/nexo_credito_bruto.db")` e `pd.read_sql("SELECT * FROM empresas", con)`.

## Dica de ordem de tratamento

1. Padronize nomes de colunas, espaços, maiúsculas/minúsculas, estados, datas e valores (a maior parte dos erros).
2. **Só depois** procure duplicatas (erros de formato escondem cópias que parecem diferentes).
3. Valide as chaves entre tabelas (órfãs, vazias, IDs repetidos).
4. Por último, as regras financeiras (taxas, valores líquidos, saldos, status).
Registre cada correção e quantos registros foram afetados.

## Avisos

- Esta base foi processada pelo ETL do projeto: os 24 testes de qualidade passam nos dados tratados. As 45.112 linhas brutas viram 44.364 tratadas (388 duplicatas removidas e 360 linhas rejeitadas por chave sem correspondência) e ficam 73 pendências que exigem decisão humana, como datas de pagamento ausentes que não devem ser inventadas.
- Os valores de referência do projeto (indicadores e gabarito dos exercícios) foram calculados com a versão **padrão**. Nesta versão os totais mudam um pouco; confie nos números do **seu** tratamento.
- Os dados são fictícios: nenhuma empresa, CNPJ, e-mail ou telefone é real.
- Para gerar no projeto completo: `python scripts\injetor_erros.py --meta-erro 0.5` e depois `python scripts\executar_etl.py`.
