import psycopg2, os

_cache = {}

def get_connection():
    conn = psycopg2.connect(
        database=os.getenv("DB_NAME"),
        user=os.getenv("DB_USER"),
        password=os.getenv("DB_PASSWORD"),
        host=os.getenv("DB_HOST"),
        port=os.getenv("DB_PORT"),
    )
    conn.set_client_encoding('UTF8')
    return conn
    
def load_query(filename, query_name):
    if filename not in _cache: # si pas encore chargé
        
        path = os.path.join(os.path.dirname(__file__), "queries", filename) # construit le chemin 
        
        with open(path, "r", encoding="utf-8") as f:
            content = f.read() # lit tout le contenu du fichier
        
        queries = {} # dictionnaire
        
        current_name = None
        
        current_lines = [] # Lignes SQL de la requête en cours
        
        # parcourt le fichier ligne par ligne
        for line in content.splitlines():
            
            if line.startswith("-- name:") :
                
                # si on est entrain de lire une requete on la sauvegarde dans le dictionnaire
                if current_name:
                    queries[current_name] = "\n".join(current_lines).strip()
                
                current_name = line.replace("-- name:", "").strip()
                
                # On reset les lignes pour la prochaine requête
                current_lines = []
            elif line.startswith("--"): # Si c’est un commentaire ou une ligne vide, on l’ignore
                continue
            else:
                current_lines.append(line) # Sinon, c’est une ligne SQL → on l’ajoute
        
        
        # À la fin du fichier, on sauvegarde la dernière requête
        if current_name:
            queries[current_name] = "\n".join(current_lines).strip()
        
        _cache[filename] = queries
        
    return _cache[filename][query_name]
