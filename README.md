# Google Drive to Azure Blob Storage

This project mirrors a Google Drive folder to an Azure Blob Storage container
using rclone. Google service account credentials and the Azure storage account
access key are read from Azure Key Vault at runtime; they are not baked into the
image.

**Warning:** This is a one-way `rclone sync`. Files in the destination container
or prefix that are not in the Drive folder are deleted. Use a dedicated
container or prefix, and test with disposable data first.

## Prerequisites

- Enable the Google Drive API, create a Google service account and its JSON
  key, and share the source Drive folder with the service account.
- Create an Azure Storage account with shared key access enabled and a
  destination blob container.
- Store the complete Google service account JSON as one Key Vault secret and
  the storage account access key as another. For example, upload the JSON with
  `az keyvault secret set --vault-name VAULT --name google-credentials --file /path/to/service-account.json`.
- Give the Azure identity running the script permission to read secret values
  from the vault (for example, the **Key Vault Secrets User** role when using
  Azure RBAC), and network access to the vault, Google Drive, and Blob Storage.
  The Azure identity used to access Key Vault must be provisioned separately;
  it cannot bootstrap itself from the same vault.

## Configuration

Set these environment variables before running the script or container:

| Variable | Description |
| --- | --- |
| `KEY_VAULT_NAME` | Key Vault name. |
| `GOOGLE_CREDENTIALS_SECRET` | Name of the secret containing the Google service account JSON. |
| `AZURE_STORAGE_KEY_SECRET` | Name of the secret containing the storage account access key. |
| `GOOGLE_DRIVE_FOLDER_ID` | ID of the source Google Drive folder. |
| `AZURE_STORAGE_ACCOUNT` | Storage account name. |
| `AZURE_STORAGE_CONTAINER` | Destination container name. |
| `AZURE_STORAGE_PREFIX` | Optional destination path within the container. |
| `AZURE_USE_MANAGED_IDENTITY` | Set to `true` to log in using Azure managed identity. Otherwise an existing Azure CLI login is required. |
| `AZURE_CLIENT_ID` | Optional client ID of a user-assigned managed identity. |

The script requires `az` and `rclone` on `PATH`. For a local run, authenticate
with `az login`, export the variables above, and run:

```sh
./sync.sh
```

For a container running on an Azure host with a managed identity, build the
image and pass the configuration (the host must expose its managed identity
endpoint to the container):

```sh
docker build -t sync-gdrive-to-az .
docker run --rm \
  -e AZURE_USE_MANAGED_IDENTITY=true \
  -e KEY_VAULT_NAME=my-vault \
  -e GOOGLE_CREDENTIALS_SECRET=google-credentials \
  -e AZURE_STORAGE_KEY_SECRET=storage-key \
  -e GOOGLE_DRIVE_FOLDER_ID=my-folder-id \
  -e AZURE_STORAGE_ACCOUNT=mystorageaccount \
  -e AZURE_STORAGE_CONTAINER=drive-backup \
  -e AZURE_STORAGE_PREFIX=drive-folder \
  sync-gdrive-to-az
```

Alternatively, for a local container, omit `AZURE_USE_MANAGED_IDENTITY` and
mount an already authenticated Azure CLI profile with
`-v "$HOME/.azure:/root/.azure"`. Treat this profile as sensitive. The Google
JSON is written to a private temporary directory and removed when the script
exits; the storage key is passed to rclone in its environment.

Each invocation runs once. Schedule it externally for recurring syncs. GitHub
Actions builds pull requests and publishes `latest` and commit-SHA tags to
`ghcr.io/<owner>/<repository>` on pushes to `main` (and manual runs on `main`).
