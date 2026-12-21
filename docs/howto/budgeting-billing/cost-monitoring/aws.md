(howto:cost-monitoring:enable-aws)=
# Enable JupyterHub Cost Monitoring

The JupyterHub Cost Monitoring system consists of the [jupyterhub-cost-monitoring](https://github.com/2i2c-org/jupyterhub-cost-monitoring/) backend and Grafana cloud cost dashboards
that use the backend as a data source.

Checkout the [topic guide](#topic:monitoring-alerting:cost-monitoring) for more information on the system.

## Steps

### 1. Enable cost monitoring system

The cost monitoring system requires a service account with the IAM permissions to read billing data from AWS Cost Explorer API. This is unconditionally enabled with the terraform variable `enable_jupyterhub_cost_monitoring` that sets up an IAM role, IAM policy and Kubernetes service account annotation.

See `terraform/aws/variables.tf` and `terraform/aws/cost-monitoring.tf` for the configuration.

(howto:cost-monitoring:activate-tags)=
### 2. Activate cost allocation tags

We can activate cost allocation tags for AWS accounts that we have billing permissions for (either through the 2i2c SSO or a standalone account), but not for AWS accounts that are managed by a community where we do not have billing permissions.

:::{note}
Activating cost allocation tags is always disabled by default and must be explicitly enabled on a per-community basis.
:::

:::::{tab-set}

::::{tab-item} Internal
:sync: member-2i2c

AWS accounts managed by the [2i2c SSO](#cloud-access:aws-sso) have cost allocation tags already enabled with the overarching billing account. Cost tags only need to be activated once per AWS organization.

See the [topic guide](#topic:monitoring-alerting:cost-monitoring) for more information on which cost allocation tags are activated.
::::

::::{tab-item} External & billing
:sync: standalone

Explicitly activate the cost allocation tags by setting

```bash
enable_jupyterhub_cost_tags = true
```

in the `terraform/aws/projects/<cluster_name>.tf` file.

If the apply operation fails with the following errors:

1. _Tag keys not found_

   While it sounds like cloud resources haven't been tagged, its probably because
   the billing system hasn't yet detected them. It runs a few times a day, so you
   may need to wait a few hours for the billing system to have detected each tag
   at least once.

2. _Linked account doesn't have access to cost allocation tags._

   This means we do not have billing permissions on the AWS account and is likely managed by a community (see Community-managed account).
::::

::::{tab-item} External & billing 🔐
:sync: member-community

We require a community member with the relevant billing permissions to enable the cost allocation tags on our behalf.

Below is a template message you can send to the technical contact. Note that `<$CLUSTER_NAME>` should be updated to the community's cluster name.


> In order for 2i2c to enable the cloud cost monitoring feature for your community, the following changes needs to be made in the AWS organization's management account:
>
> 1. Declare that linked member accounts are allowed to access Cost Explorer.
>
>    This can be done via "Billing and Cost Management" -> "Cost Management Preferences", where the checkbox "Linked account access" should be checked.
>
> 2. Enable a specific set of cost allocation tags.
>
>    This can be done via "Billing and Cost Management" -> "Cost Allocation Tags".
>
>    The tags that to be activated are:
>
>    - `2i2c:hub-name`
>    - `2i2c.org/cluster-name`
>    - `2i2c:node-purpose`
>    - `2i2c.org/volume-purpose`
>    - `alpha.eksctl.io/cluster-name`
>    - `kubernetes.io/cluster/<$CLUSTER_NAME>`
>    - `kubernetes.io/created-for/pvc/name`
>    - `kubernetes.io/created-for/pvc/namespace`

::::

::::{tab-item} External & managed billing
:sync: managed-community

Certain AWS Resellers may provide their own set of supported cost tags. `jupyterhub-cost-monitoring` can be configured to query against a different set of tags, and the infrastructure provisioned by 2i2c can be configured to use the same values. The following configuration can be set to declare the externally managed tags at the infrastructure level:

```{code} terraform
:filename: terraform/aws/projects/$CLUSTER_NAME.tfvars
:name: tf-ext-cost-tags
# Do not try to activate tags
enable_jupyterhub_cost_tags = false

# Define external tags
external_cost_tags = {
  cluster_name : "Project",
  hub_name : "SubProject",
  purpose : "Group"
}
```
```{code} jsonnet
:filename: eksctl/$CLUSTER_NAME.eksctl
:name: eksctl-ext-cost-tags
local costTags = import './libsonnet/cost-tags.jsonnet';

local costTagsScheme = costTags.buildDefaultCostTags(true) + costTags.adaptExternalCostTags(
  clusterName=['Project'],
  hubName=['SubProject'],
  purpose=['Group'],
);
local c = cluster.makeCluster(
  ...,
  costTagsScheme=costTagsScheme
);
c
```

Meanwhile, we must also ensure that dynamically created resources use the proper tags, e.g. Prometheus, Grafana, and JupyterHub:
```{code} yaml
:filename: config/clusters/$CLUSTER_NAME/support.values.yaml
:name: helm-ext-cost-tags-support
storageClass:
  aws:
    enabled: true
    name: &storageClass gp3-rwo-retain-support
    type: gp3
    parameters:
      tagSpecification_1: Project=<CLUSTER_NAME>
      tagSpecification_2: SubProject=support
grafana:
  persistence:
    storageClassName: *storageClass
prometheus:
  alertmanager:
    persistence:
      storageClass: *storageClass
  server:
    persistentVolume:
      storageClass: *storageClass

```
```{code} yaml
:filename: config/clusters/$CLUSTER_NAME/prod.values.yaml
:name: helm-ext-cost-tags-hub
hubDBStorageClass:
  aws:
    enabled: true
    name: &storageClass gp3-rwo-retain-prod
    type: gp3
    parameters:
      tagSpecification_1: Project=<CLUSTER_NAME>
      tagSpecification_2: SubProject=prod

jupyterhub:
  hub:
    db:
      pvc:
        storageClassName: *storageClass
```
Finally, we must configure `jupyterhub-cost-monitoring` to filter by these tags rather than the defaults:
```{code} yaml
:filename: config/clusters/$CLUSTER_NAME/support.values.yaml
jupyterhub-cost-monitoring:
  config:
    AWSCostExplorer:
      attributable_costs_filter:
        Or:
        - Tags:
            Key: Project
            MatchOptions:
            - EQUALS
            Values:
            - "<CLUSTER_NAME>"
      core_costs_filter:
        Or:
        - And:
          - Dimensions:
              Key: SERVICE
              MatchOptions:
              - EQUALS
              Values:
              - EC2 - Other
          - Tags:
              Key: Group
              MatchOptions:
              - EQUALS
              Values:
              - core
        - And:
          - Dimensions:
              Key: SERVICE
              MatchOptions:
              - EQUALS
              Values:
              - Amazon Elastic Compute Cloud - Compute
          - Tags:
              Key: Group
              MatchOptions:
              - EQUALS
              Values:
              - core
        - And:
          - Dimensions:
              Key: SERVICE
              MatchOptions:
              - EQUALS
              Values:
              - EC2 - Other
          - Dimensions:
              Key: USAGE_TYPE_GROUP
              MatchOptions:
              - EQUALS
              Values:
              - 'EC2: NAT Gateway - Running Hours'
              - 'EC2: NAT Gateway - Data Processed'
        - And:
          - Dimensions:
              Key: SERVICE
              MatchOptions:
              - EQUALS
              Values:
              - EC2 - Other
          - Tags:
              Key: Group
              MatchOptions:
              - EQUALS
              Values:
              - hub-db-dir
        - And:
          - Dimensions:
              Key: SERVICE
              MatchOptions:
              - EQUALS
              Values:
              - EC2 - Other
          - Tags:
              Key: SubProject
              MatchOptions:
              - EQUALS
              Values:
              - support
      home_storage_costs_filter:
        Tags:
          Key: Group
          MatchOptions:
          - EQUALS
          Values:
          - home-nfs
      hub_name_tag: SubProject
```
::::


:::::

### 3. (optional) Backfill billing data

You can optionally backfill billing data to tags having been around for a while
but not enabled as cost allocation tags.

You can request this to be done once a day, and it takes a several hours to
process the request. Make a request through the AWS web console by navigating to
"Cost allocation tags" under "Billing and Cost Management", then from there
click the "Backfill tags" button.

### 4. Install `jupyterhub-cost-monitoring` Helm chart

The helm deployment is unconditionally enabled with jsonnet, unless explicitly overridden in the `config/clusters/<cluster_name>/support.values.yaml` file, and the configuration is automatically defined in the `helm-charts/support/values.jsonnet` file.

You can manually deploy the support chart with:

```bash
deployer deploy-support $CLUSTER_NAME
```

:::{note}
AWS IAM resources for the cost monitoring system are enabled by default via terraform and the helm chart deployment is also enabled by default.

Activating cost allocation tags is always *disabled* by default and must be explicitly enabled.

If you would like to disable the cost monitoring system, you can set

```bash
enable_jupyterhub_cost_monitoring = false
```

in the `terraform/aws/projects/<$CLUSTER_NAME>.tfvars` file and

```yaml
jupyterhub-cost-monitoring:
  enabled: false
```

in the `config/clusters/<$CLUSTER_NAME>/support.values.yaml` file.
:::

## Troubleshooting

If you don't see data in the cost monitoring dashboard, you may want to look to
ensure the `jupyterhub-cost-monitoring` deployment's pod is running in the support namespace, or if it reports errors in its logs.

## References

[https://github.com/2i2c-org/jupyterhub-cost-monitoring/](https://github.com/2i2c-org/jupyterhub-cost-monitoring/)
