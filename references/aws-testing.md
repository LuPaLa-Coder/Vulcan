# AWS — testing

## Testing Cloud-Native AWS

### Mocking SDK AWS

Usa **Amazon.Lambda.TestUtilities** per Lambda context finti e **Moq** (o NSubstitute) per mockare le interfacce `IAmazonDynamoDB`, `IAmazonSQS`, `IAmazonS3`:

```csharp
var mockDynamoDb = new Mock<IAmazonDynamoDB>();
mockDynamoDb.Setup(x => x.GetItemAsync(It.IsAny<GetItemRequest>(), default))
    .ReturnsAsync(new GetItemResponse { Item = new Dictionary<string, AttributeValue> { ... } });
```

### Integration test con LocalStack

```yaml
# docker-compose.yml per test
services:
  localstack:
    image: localstack/localstack:latest
    ports:
      - "4566:4566"
    environment:
      SERVICES: dynamodb,sqs,s3,lambda
```

```csharp
// TestContainers per test .NET
var localstack = new LocalStackBuilder()
    .WithEnvironment("SERVICES", "dynamodb,sqs")
    .Build();
await localstack.StartAsync();
```

### IaC testing

- **cdk-nag**: pacchetto `cdk-nag` per validare gli stack CDK contro AWS Well-Architected rules. Integra in `cdk synth`:
  ```csharp
  Aspects.of(stack).Add(new AwsSolutionsChecks());
  ```
- Per stack **Terraform** (se non CDK): **checkov** o **tfsec** come complemento equivalente a cdk-nag.
- **TaskCat** (CloudFormation): test multi-region dei template SAM/CloudFormation.
