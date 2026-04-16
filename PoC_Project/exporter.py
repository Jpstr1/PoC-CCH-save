import boto3, io, csv, os

_s3_client = None

def get_s3_client():
    global _s3_client
    if _s3_client is None:
        _s3_client = boto3.client(
            "s3",
            endpoint_url=os.getenv("AWS_ENDPOINT_URL"),
            aws_access_key_id=os.getenv("AWS_ACCESS_KEY_ID"),
            aws_secret_access_key=os.getenv("AWS_SECRET_ACCESS_KEY")
        )
    return _s3_client


class QueryCSVReader(io.IOBase):
    # Adaptateur agissant comme un fichier en lecture (file-like object) pour transformer 
    # à la volée par lots les résultats de DB en flux binaire CSV performant.
    
    def __init__(self, cursor, headers, batch_size=5000):
        self.cursor = cursor
        self.headers = headers
        self.batch_size = batch_size
        self.buffer = bytearray()     # Array mutable au lieu de listes de string, plus perfo!
        self.headers_written = False  
        self.text_buf = io.StringIO() # Pool réutilisable pour le writer
        self.writer = csv.writer(self.text_buf, delimiter=";")
        
    def readable(self):
        return True
        
    def read(self, size=-1):
        if not self.headers_written:
            self.headers_written = True
            if self.headers:
                self.writer.writerow(self.headers)
                self.buffer.extend(self.text_buf.getvalue().encode('utf-8'))
                self.text_buf.seek(0)
                self.text_buf.truncate(0)
                
        while size == -1 or len(self.buffer) < size:
            rows = self.cursor.fetchmany(self.batch_size)
            if not rows:
                break 
            self.writer.writerows(rows)
            self.buffer.extend(self.text_buf.getvalue().encode('utf-8'))
            self.text_buf.seek(0)     # Recyclage du Buffer => Évite les Garbage Collections
            self.text_buf.truncate(0) # Nettoie le stream text interne
            if size == -1:
                continue
                
        if size == -1 or size >= len(self.buffer):
            res = bytes(self.buffer)
            self.buffer.clear()
            return res
        else:
            res = bytes(self.buffer[:size])
            del self.buffer[:size] # Extraction propre sans recréer le buffer total
            return res


def upload_stream_to_s3(key, cursor, headers, batch_size=5000):
    try:
        print(f"upload start {key}")
        reader = QueryCSVReader(cursor, headers, batch_size)
        get_s3_client().upload_fileobj(reader, "poc", key)
        print(f"[OK] Upload réussi : {key} \n\n")
    except Exception as e:
        print(f"[ERREUR] Échec upload {key} : {e}")


def upload_file_to_s3(key, file_path):
    try:
        print(f"upload start {key}")
        get_s3_client().upload_file(file_path, "poc", key)
        print(f"[OK] Upload réussi : {key} \n\n")
    except Exception as e:
        print(f"[ERREUR] Échec upload {key} : {e}")


def upload_reader_to_s3(key, reader):
    # Cette fonction envoie vers S3/MinIO un "reader" (objet qui expose .read()).
    # Exemple typique : un flux généré à la volée, sans créer de fichier local.
    # Intérêt : moins d'I/O disque et meilleure performance sur de gros volumes.
    try:
        print(f"upload start {key}")
        # upload_fileobj lit progressivement le reader jusqu'à la fin,
        # ce qui est parfait pour un export en streaming.
        get_s3_client().upload_fileobj(reader, "poc", key)
        print(f"[OK] Upload réussi : {key} \n\n")
    except Exception as e:
        print(f"[ERREUR] Échec upload {key} : {e}")