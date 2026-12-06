
from pathlib import Path
import csv

pasta = Path("dados_brutos")

for arquivo in sorted(pasta.glob("*.csv")):

    for encoding in ["utf-8-sig", "cp1252"]:

        try:
            with open(
                arquivo,
                "r",
                encoding=encoding,
                newline=""
            ) as f:

                amostra = f.read(4096)
                f.seek(0)

                delimitador = csv.Sniffer().sniff(
                    amostra,
                    delimiters=";,|\t"
                ).delimiter

                leitor = csv.reader(
                    f,
                    delimiter=delimitador
                )

                cabecalho = next(leitor, [])
                quantidade = sum(1 for _ in leitor)

            break

        except UnicodeDecodeError:
            continue

    else:
        print(f"Erro de codificação: {arquivo.name}")
        continue

    print("\n" + "=" * 60)
    print(f"ARQUIVO: {arquivo.name}")
    print(f"ENCODING: {encoding}")
    print(f"DELIMITADOR: {repr(delimitador)}")
    print(f"REGISTROS: {quantidade}")
    print(f"COLUNAS: {len(cabecalho)}")

    for coluna in cabecalho:
        print(f" - {coluna}")
