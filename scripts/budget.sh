#!/bin/bash
set -eu
email=$(az account show --query user.name -o tsv)
url="https://management.azure.com/subscriptions/$(az account show --query id -o tsv)/providers/Microsoft.Consumption/budgets/shortlist-lab?api-version=2023-11-01"
az rest --method put --url "$url" --body "{\"properties\":{\"category\":\"Cost\",\"amount\":5,\"timeGrain\":\"Monthly\",\"timePeriod\":{\"startDate\":\"$(date -u +%Y-%m-01)T00:00:00Z\"},\"notifications\":{\"Actual80\":{\"enabled\":true,\"operator\":\"GreaterThanOrEqualTo\",\"threshold\":80,\"contactEmails\":[\"$email\"]},\"Actual100\":{\"enabled\":true,\"operator\":\"GreaterThanOrEqualTo\",\"threshold\":100,\"contactEmails\":[\"$email\"]}}}}" --query '{amount:properties.amount,period:properties.timeGrain,alerts:keys(properties.notifications)}'
