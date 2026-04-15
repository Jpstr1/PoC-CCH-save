# PoC – Contrôle / Check données (CCH)

## Documentation

Scripts Python : `rds_to_s3`, `exporter`, `db`, `main`, `queries/`

---

## 1. Présentation du projet

Script Python d'extraction et de contrôle de données entre une base **PostgreSQL (CCH)** et un stockage objet **S3**.

Il exécute une série de requêtes SQL de contrôle qualité puis exporte les résultats en **CSV** dans un bucket S3, organisés par **date** et **tenant**.

### Prérequis

- Python 3.x  
- PostgreSQL accessible (local ou réseau)  
- MinIO en local ou AWS S3  
- Dépendances :
```bash
pip install psycopg2 boto3 python-dotenv
````

### Lancement

```bash
py main.py
```

---

## 2. Structure du projet

<img width="426" height="751" alt="Capture d&#39;écran 2026-04-13 115026" src="https://github.com/user-attachments/assets/03dce6f5-7d79-4378-9fc9-35d7fe57591a" />


### Fichiers SQL (`queries/`)

* `0_comptes.sql` → état des comptes
* `1_ezyness.sql` → cohérence mouvements
* `2_operations_invalides.sql` → opérations invalides
* `3_paiements_sans_commande.sql`
* `4_commandes_non_reparties.sql`
* `5_remboursements.sql`
* `6_rapports_quicksight.sql` (inactif en local)

### Nommage des requêtes SQL

Chaque requête est identifiée par :

```sql
-- name: nom_requete
SELECT ...
```

`db.py` parse ces blocs et les met en cache.

### Appel dans `rds_to_s3.py`

```python
stream_query_to_s3(
    connection,
    load_query("1_ezyness.sql", "1_2_coherence_mouvements_internes"),
    f"exports/{today}/global/1_2...",
    H_1_2
)
```

---

## 3. Sorties S3

Structure des exports :

```
exports/
  YYYY-MM-DD/
    0_1_solde.csv
    0_2_paiements.csv
    global/
      1_1_*.csv
      ...
      5_1_*.csv
```

Un fichier vide = **aucune anomalie détectée**.

---

## 4. Rapports QuickSight

Requêtes **6.x** → AWS Redshift
➡️ Inactives en local (commentées)

---

## 5. Configuration (Environnement)

Toute la configuration sensible est gérée de manière sécurisée sans être codée en dur.
Vous devez créer un fichier `.env` à la racine pour renseigner :

### Fichier `.env`

```ini
# --- Base de données ---
DB_NAME=kuba
DB_USER=kubamaster
DB_PASSWORD=mot_de_passe
DB_HOST=localhost
DB_PORT=5433

# --- S3 (AWS/Minio) ---
AWS_ENDPOINT_URL=http://localhost:9000
AWS_ACCESS_KEY_ID=admin
AWS_SECRET_ACCESS_KEY=password
```

*Les identifiants et mot de passes sont obligatoires. Sans eux, l'application crashera (`KeyError`).*
* Le bucket `poc` doit être présent sur S3.

---

## 6. Travaux en cours

Voir : `TODO.md`

```
```
