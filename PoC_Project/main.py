from db import get_connection
from rds_to_s3 import run
from dotenv import load_dotenv

def main():
    load_dotenv()
    connection = get_connection()
    try:
        run(connection)
    finally:
        connection.close()
        print("[OK] Connexion DB fermée.")

if __name__ == "__main__":
    main()
    
# Le main ne sert qu'à lancer le controller en lui donnant la connexion à la bdd, rds_to_s3.py fera appel à l'exporter.
