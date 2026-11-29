# Backend integration tests

These tests send HTTP requests to a running API and use its configured SQL Server and Azurite blob storage. 

Start the backend services from the repository root:

```powershell
docker compose up -d db blob api
```

Run the integration suite from the repository root:

```powershell
dotnet test .\backend\tests\backend.IntegrationTests\backend.IntegrationTests.csproj --filter "Category=Integration"
```

The API defaults to `http://localhost:8080/`. The API's blob public endpoint must be reachable by the test runner; the default Docker Compose configuration exposes it at `http://localhost:10000`.