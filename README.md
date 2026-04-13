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
pip install psycopg2 boto3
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
cursor.execute(load_query("1_ezyness.sql", "1_2_coherence_mouvements_internes"))
results = cursor.fetchall()
```

---

## 3. Sorties S3

Structure des exports :

```
exports/
  YYYY-MM-DD/
    NAM/
      0_1_solde.csv
      0_2_paiements.csv
    RGE/
      ...
    BZH/
      ...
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

## 5. Configuration actuelle (PoC)

### Base de données (`db.py`)

```python
database = "db_test"
user = "postgres"
password = "password"
host = "localhost"
port = 5432
```

### S3 / MinIO (`exporter.py`)

```python
s3 = boto3.client(
    "s3",
    endpoint_url="http://localhost:9000",
    aws_access_key_id="admin",
    aws_secret_access_key="password"
)
```

* MinIO doit tourner sur `localhost:9000`
* Bucket `poc` requis

---

## 6. Migration production

Voir : `doc_migration`

---

## 7. Travaux en cours

Voir : `TODO.md`

```
```
