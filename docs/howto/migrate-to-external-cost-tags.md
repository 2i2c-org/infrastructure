(howto:migrate-external-cost-tags)=
# Migrate to an external AWS organization with managed cost tags

Certain organizations do not provide control over the cost tags used by the billing account. In such instances, we must change our cost-tagging system to match the preferred tag scheme. In [](./budgeting-billing/cost-monitoring/aws.md), the process of enabling cost monitoring on AWS accounts with externally managed cost tags is outlined. In this guide, we'll walk over the extra steps that are required to migrate existing infrastructure.

## Approach A: Minimal disruption
Most of the work in migrating to a new set of cost-tags stems from the re-tagging of existing resources. Whilst some resources like the EBS volumes, S3 buckets, and eksctl nodepools can easily be recreated and/or patched, others like the underlying EKS cluster are slow to recreate and require rebuilding much of the deployment. As such, whilst we can trivially retag some of the infrastructure, there are a number of resources that we must _patch_ instead of relying upon Terraform.

1. Move the project to the new AWS Organization. Ensure that at least one engineer has full `AdministratorAccess` policies with the ability to read from billing APIs.
2. Recreate the user and core nodes (using nodepool taints instead of draining the user nodes) with the new tags (via the [eksctl `costTagsScheme` parameter](#eksctl-ext-cost-tags)). It may not be necessary to do this (see (4), but it's a lot easier to reason about).
3. Update the Terraform-managed resources with this new scheme (via the [`external_cost_tags` variable](#tf-ext-cost-tags)).
4. Patch the AWS StackFormation Stacks which have `alpha.eksctl.io/cluster-name` and are neither nodegroups nor the cluster itself. Set tags via
   ```bash
   aws cloudformation --region <REGION> update-stack --stack-name=<STACK-NAME> --tags='[<NEW-TAGS-CLOBBER>]' --capabilities CAPABILITY_IAM --use-previous-template
   ```
5. Patch the remaining AWS resources via the resource manager with `aws resourcegroupstaggingapi --region <REGION> tag-resources`.
6. Deploy the new storage classes seen in @helm-ext-cost-tags-hub and @helm-ext-cost-tags-support, without switching any existing PVCs to use them.
7. Scale down each deployment/stateful-set that uses a PVC (like Prometheus). Back up the manifests for the PVC and PV from Kubernetes, and then delete them both. Recreate the manifests, removing the `claimRef` from the PV, and updating the `storageClassName` in each case.
8. Use `kubectl apply` to create the PV and the PVC.
9. Update the values for the hub and the support charts to use these new storage classes with the various PVCs.
10. Re-deploy the hub and storage charts. Now the proper storage class will be set on the PVCs, although it won't have modified the tags — this only happens at volume creation time, which is one of the reasons we performed step (5).

:::{note} Choose Tags Wisely
In general, you should ensure that each family of tag is remapped into the new external scheme. For example, if a resource has `JHCM:ClusterName`, and you're using `Project` as the equivalent, then you should set `Project` to the appropriate value.
:::

Where downtime is highly undesirable, we can

## Approach B: Consistency of infrastructure
