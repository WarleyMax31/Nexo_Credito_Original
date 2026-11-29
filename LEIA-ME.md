# Nexo Crédito Corporativo — Projeto de Ciência de Dados

## Sobre o projeto

O **Nexo Crédito Corporativo** é um projeto educacional de análise de dados desenvolvido a partir de uma base de dados fictícia do setor financeiro.

O projeto simula operações de uma empresa de crédito corporativo, envolvendo análise de crédito, empresas, contratos, antecipação de recebíveis, pagamentos, parcelas, garantias e despesas operacionais.

O objetivo é aplicar conceitos de Ciência de Dados para transformar dados brutos em informações estruturadas, contribuindo para análises financeiras, identificação de riscos e apoio à tomada de decisões.

> Todos os dados utilizados são fictícios e foram criados exclusivamente para fins de estudo e desenvolvimento de portfólio.

## Objetivos do projeto

- Desenvolver habilidades práticas em análise e tratamento de dados.
- Identificar inconsistências, duplicidades e dados ausentes.
- Aplicar técnicas de limpeza e padronização de dados.
- Explorar informações financeiras e operacionais.
- Desenvolver análises que auxiliem na identificação de riscos de crédito.
- Preparar dados para análises e construção de indicadores de negócio.

## Tecnologias utilizadas

| Tecnologia | Aplicação |
|---|---|
| Python | Desenvolvimento e manipulação dos dados |
| Pandas | Limpeza, tratamento e análise de dados |
| Jupyter Notebook | Desenvolvimento das análises |
| SQL / MySQL | Consultas e gerenciamento de dados |
| Power BI | Visualização e construção de indicadores |

## Estrutura do projeto

```text
Nexo_Credito_Original/
│
├── dados_brutos/
│   ├── analises_credito.csv
│   ├── antecipacao_recebiveis.csv
│   ├── antecipacoes.csv
│   ├── clientes_contatos.csv
│   ├── contratos.csv
│   ├── despesas_operacionais.csv
│   ├── empresas.csv
│   ├── garantias.csv
│   ├── historico_status.csv
│   ├── metas_mensais.csv
│   ├── operacoes_credito.csv
│   ├── pagamentos.csv
│   ├── parcelas.csv
│   ├── recebiveis.csv
│   ├── receitas_financeiras.csv
│   ├── renegociacoes.csv
│   └── sacados.csv
│
├── dados_tratados/
│   ├── Dados_dos_Clientes.ipynb
│   ├── analises_creditos.ipynb
│   ├── antecipacao.ipynb
│   ├── antecipacao_recebiveis.ipynb
│   ├── contratos.ipynb
│   ├── despesas_operacionais.ipynb
│   ├── empresas.ipynb
│   └── garantias.ipynb
│
├── .gitignore
└── LEIA-ME.md
```

## Etapas de desenvolvimento

### 1. Exploração dos dados
- Conhecimento das estruturas das tabelas.
- Identificação dos tipos de dados.
- Análise da quantidade de registros e colunas.
- Verificação inicial da qualidade dos dados.

### 2. Tratamento e limpeza
- Identificação e tratamento de valores ausentes.
- Remoção de espaços desnecessários.
- Padronização de textos e categorias.
- Conversão de datas e valores monetários.
- Identificação e análise de registros duplicados.
- Verificação de consistência entre tabelas.

### 3. Análise de crédito
- Classificação de clientes por score de crédito.
- Análise do percentual de endividamento.
- Comparação entre limites solicitados e aprovados.
- Identificação de situações de risco.
- Construção de indicadores para apoiar decisões de crédito.

### 4. Análise financeira e operacional
- Análise de contratos e operações de crédito.
- Estudo de antecipação de recebíveis.
- Análise de pagamentos e parcelas.
- Acompanhamento de despesas operacionais.
- Exploração de garantias e renegociações.

## Base de dados

O projeto utiliza 17 arquivos CSV fictícios, representando diferentes áreas de uma operação financeira.

A versão de estudo contém inconsistências introduzidas propositalmente para permitir a prática de técnicas de qualidade e tratamento de dados.

## Resultados e aprendizado

O desenvolvimento do projeto proporciona experiência prática em:

- Manipulação e análise de dados com Python e Pandas.
- Tratamento e padronização de bases de dados.
- Identificação de inconsistências e problemas de qualidade.
- Análise exploratória de dados.
- Interpretação de indicadores financeiros.
- Aplicação de conceitos de análise de crédito e apoio à decisão.

## Autor

**Warley Max**

Estudante de Engenharia de Software | Formação em Ciência de Dados pela Harve.

Interesses: Ciência de Dados, Análise de Dados, Engenharia de Dados, Machine Learning e Inteligência Artificial Generativa.

[GitHub](https://github.com/WarleyMax31)

---

*Projeto desenvolvido para fins educacionais e composição de portfólio profissional.*
