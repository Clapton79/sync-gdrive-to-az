#!/bin/sh
set -eu

: "${KEY_VAULT_NAME:?Set KEY_VAULT_NAME}"
: "${GOOGLE_CREDENTIALS_SECRET:?Set GOOGLE_CREDENTIALS_SECRET}"
: "${AZURE_STORAGE_KEY_SECRET:?Set AZURE_STORAGE_KEY_SECRET}"
: "${GOOGLE_DRIVE_FOLDER_ID:?Set GOOGLE_DRIVE_FOLDER_ID}"
: "${AZURE_STORAGE_ACCOUNT:?Set AZURE_STORAGE_ACCOUNT}"
: "${AZURE_STORAGE_CONTAINER:?Set AZURE_STORAGE_CONTAINER}"

if [ "${AZURE_USE_MANAGED_IDENTITY:-false}" = "true" ]; then
    if [ -n "${AZURE_CLIENT_ID:-}" ]; then
        az login --identity --username "$AZURE_CLIENT_ID" --only-show-errors --output none
    else
        az login --identity --only-show-errors --output none
    fi
fi

umask 077
credentials_dir=$(mktemp -d)
trap 'rm -rf "$credentials_dir"' EXIT
trap 'exit 1' HUP INT TERM

az keyvault secret show --vault-name "$KEY_VAULT_NAME" \
    --name "$GOOGLE_CREDENTIALS_SECRET" --query value --output tsv \
    --only-show-errors > "$credentials_dir/google.json"
if [ ! -s "$credentials_dir/google.json" ]; then
    echo "Google credentials secret is empty" >&2
    exit 1
fi

RCLONE_CONFIG_GDRIVE_TYPE=drive
RCLONE_CONFIG_GDRIVE_SCOPE=drive.readonly
RCLONE_CONFIG_GDRIVE_ROOT_FOLDER_ID=$GOOGLE_DRIVE_FOLDER_ID
RCLONE_CONFIG_GDRIVE_SERVICE_ACCOUNT_FILE=$credentials_dir/google.json
RCLONE_CONFIG_AZURE_TYPE=azureblob
RCLONE_CONFIG_AZURE_ACCOUNT=$AZURE_STORAGE_ACCOUNT
RCLONE_CONFIG_AZURE_KEY=$(az keyvault secret show --vault-name "$KEY_VAULT_NAME" \
    --name "$AZURE_STORAGE_KEY_SECRET" --query value --output tsv --only-show-errors)
if [ -z "$RCLONE_CONFIG_AZURE_KEY" ]; then
    echo "Azure storage key secret is empty" >&2
    exit 1
fi
export RCLONE_CONFIG_GDRIVE_TYPE RCLONE_CONFIG_GDRIVE_SCOPE
export RCLONE_CONFIG_GDRIVE_ROOT_FOLDER_ID RCLONE_CONFIG_GDRIVE_SERVICE_ACCOUNT_FILE
export RCLONE_CONFIG_AZURE_TYPE RCLONE_CONFIG_AZURE_ACCOUNT RCLONE_CONFIG_AZURE_KEY

destination="azure:$AZURE_STORAGE_CONTAINER"
if [ -n "${AZURE_STORAGE_PREFIX:-}" ]; then
    destination="$destination/${AZURE_STORAGE_PREFIX#/}"
fi

rclone sync gdrive: "$destination"
