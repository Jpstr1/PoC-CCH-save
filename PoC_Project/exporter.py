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
        s3.put_object(Bucket="poc", Key=key, Body=to_csv_buffer(data))
        print(f"[OK] Upload réussi : {key}")
    except Exception as e:
        print(f"[ERREUR] Échec upload {key} : {e}")