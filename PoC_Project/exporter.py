import boto3, io, csv

s3 = boto3.client(
    "s3",
    endpoint_url="http://localhost:9000",
    aws_access_key_id="admin",
    aws_secret_access_key="password"
)

def to_csv_buffer(data, headers=None):
    buffer = io.StringIO()
    writer = csv.writer(buffer)
    if headers:
        writer.writerow(headers)
    writer.writerows(data)
    return buffer.getvalue()
    
def upload_to_s3(key, data, headers=None):
    try:
        print("upload start", key)
        s3.put_object(Bucket="poc", Key=key, Body=to_csv_buffer(data, headers))
        print(f"[OK] Upload réussi : {key} \n\n")
    except Exception as e:
        print(f"[ERREUR] Échec upload {key} : {e}")

class QueryCSVReader(io.IOBase):
    # Adaptateur agissant comme un fichier en lecture (file-like object) pour transformer 
    # à la volée par morceaux (batchs) les résultats de la base de données en flux binaire CSV.
    
    def __init__(self, cursor, headers, batch_size=5000):
        self.cursor = cursor          # Curseur DB (ex: psycopg2, sqlite3...)
        self.headers = headers        # Liste des noms de colonnes pour la 1ère ligne
        self.batch_size = batch_size  # Nb de lignes récupérées par lot depuis la DB
        self.buffer = b""             # Buffer interne en bytes (données CSV en attente)
        self.headers_written = False  # Flag : l'en-tête a-t-il déjà été écrit ?
        
    def readable(self):
        # Indique à io.IOBase que ce stream est lisible
        return True
        
    def read(self, size=-1):
        # --- Écriture de l'en-tête (une seule fois) ---
        if not self.headers_written:
            self.headers_written = True
            if self.headers:
                buf = io.StringIO()
                csv.writer(buf, delimiter=";").writerow(self.headers)
                # Conversion string → bytes et ajout au buffer
                self.buffer += buf.getvalue().encode('utf-8')
                
        # --- Remplissage du buffer par lots ---
        # Continue à fetcher depuis la DB tant qu'on n'a pas assez de données
        # (ou jusqu'à épuisement si size=-1 = tout lire)
        while size == -1 or len(self.buffer) < size:
            rows = self.cursor.fetchmany(self.batch_size)
            if not rows:
                break  # Plus de données en DB → on arrête
            buf = io.StringIO()
            csv.writer(buf, delimiter=";").writerows(rows)
            self.buffer += buf.getvalue().encode('utf-8')
            if size == -1:
                continue  # Pas de limite : on vide complètement le curseur
                
        # --- Retour des données ---
        if size == -1 or size >= len(self.buffer):
            # Lecture totale : on vide et retourne tout le buffer
            res = self.buffer
            self.buffer = b""
            return res
        else:
            # Lecture partielle : on découpe exactement `size` bytes
            res = self.buffer[:size]
            self.buffer = self.buffer[size:]
            return res

def upload_stream_to_s3(key, cursor, headers, batch_size=5000):
    try:
        print(f"upload start {key}")
        reader = QueryCSVReader(cursor, headers, batch_size)
        s3.upload_fileobj(reader, "poc", key)
        print(f"[OK] Upload réussi : {key} \n\n")
    except Exception as e:
        print(f"[ERREUR] Échec upload {key} : {e}")