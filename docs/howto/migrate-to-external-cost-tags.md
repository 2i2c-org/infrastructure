(howto:migrate-external-cost-tags)=
# Migrate to an external AWS organization with managed cost tags

Certain organizations do not provide control over the cost tags used by the billing account. In such instances, we must change our cost-tagging system to match the preferred tag scheme. In [](./budgeting-billing/cost-monitoring/aws.md), the process of enabling cost monitoring on AWS accounts with externally managed cost tags is outlined. In this guide, we'll walk over the extra steps that are required to migrate existing infrastructure.

## Approach A: Minimal disruption
Most of the work in migrating to a new set of cost-tags stems from the re-tagging of existing resources. Whilst some resources like the EBS volumes, S3 buckets, and eksctl nodepools can easily be recreated and/or patched, others like the underlying EKS cluster are slow to recreate and require rebuilding much of the deployment. As such, whilst we can trivially retag some of the infrastructure, there are a number of resources that we must _patch_ instead of relying upon IAC, unless we incur the pain of recreating everything from scratch.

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

Where downtime is highly undesirable, we can opt to defer the changes to the PVC `StorageClass` to a later date — the PVCs created for the hub DB, Prometheus, Grafana, etc. are "stable" — if their volumes are imperatively tagged, they will retain those tags. However, this is not ideal from a consistency standpoint.

## Approach B: Consistency of infrastructure

The simplest approach is one that simply rebuilds the infrastructure from scratch. Whilst this can take longer (with more downtime) than option (A), it ensures that the state of the infrastructure does not subtly diverge from the ground truth.

:::{warning}
This approach has not been tested, and caution should be taken.
:::

1. Move the project to the new AWS Organization. Ensure that at least one engineer has full `AdministratorAccess` policies with the ability to read from billing APIs.
2. Patch all non-ephemeral PVs with a `Retain` reclaim policy:
   ```bash
   pv=$(kubectl get pvc -A -l "app.kubernetes.io/name in (jupyterhub, grafana, prometheus)" -o json | jq .items[].spec.volumeName -r)
   kubectl patch pv "${pv}" -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'
   ```
3. Export all of their PV and PVCs
   ```bash
   kubectl get pv ${pv} -o yaml > pv.yaml
   kubectl get pvc -A -l "app.kubernetes.io/name in (jupyterhub, grafana, prometheus)" -o yaml > pvc.yaml
   ```
4. Enable the new `StorageClass` manifests, and export them.
   ```bash
   # Don't worry about additional SCs from Helm
   kubectl get sc -l app.kubernetes.io/managed-by=Helm -o yaml > storage-classes.yaml
   ```
5. Scale down all of their respective deployments:
   ```bash
   # Includes other non-PVC dependent deployments, which is fine
   kubectl patch deployment -A -l "app.kubernetes.io/name in (jupyterhub, grafana, prometheus)" -p '{"spec":{"replicas": 0}}'
   ```
6. Tear down the cluster.
7. Rebuild the cluster from the updated `eksctl` configuration.
8. Modify the exported PVC and PV manifests to use the new storage class names.
9. Create namespaces for the hubs and support, and then apply the storage-class, PVC, and PV manifests.
8. Deploy the hubs with the storage class enabled.
