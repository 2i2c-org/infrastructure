variable "prefix" {
  type        = string
  description = <<-EOT
  Prefix for all objects created by terraform.

  Primary identifier to 'group' together resources created by
  this terraform module. Prevents clashes with other resources
  in the cloud project / account.

  Should not be changed after first terraform apply - doing so
  will recreate all resources.

  Should not end with a '-', that is automatically added.
  EOT
}

variable "project_id" {
  type        = string
  description = <<-EOT
  GCP Project ID to create resources in.

  Should be the id, rather than display name of the project.
  EOT
}

variable "billing_account_id" {
  type        = string
  description = <<-EOT
  ID of the billing account used for this project. Used to set up alerts
  for budget forecasts.
  EOT
}

variable "budget_alert_enabled" {
  type        = bool
  default     = true
  description = <<-EOT
  Enable budget alerts. Disable in cases where we do not have enough permissions
  on the billing account or cloud account to enable APIs.
  EOT
}

variable "k8s_version_prefixes" {
  type = set(string)
  # Available minor versions are picked from the GKE regular release channel. To
  # see the available versions see
  # https://cloud.google.com/kubernetes-engine/docs/release-notes-regular
  #
  # This list should list all minor versions available in the regular release
  # channel, so we may want to remove or add minor versions here over time.
  #
  default = [
    "1.31.",
    "1.32.",
    "1.33.",
    "1.34.",
    "1.35.",
    "1.36.",
    "1.37.",
    "1.38.",
    "1."
  ]
  description = <<-EOT
  A list of k8s version prefixes that can be evaluated to their latest version by
  the output defined in cluster.tf called regular_channel_latest_k8s_versions.

  For details about release channels (rapid, regular, stable), see:
  https://cloud.google.com/kubernetes-engine/docs/concepts/release-channels#channels
  EOT
}

variable "k8s_versions" {
  type = object({
    min_master_version : optional(string, null),
    core_nodes_version : optional(string, null),
    notebook_nodes_version : optional(string, null),
    dask_nodes_version : optional(string, null),
  })
  default     = {}
  description = <<-EOT
  Configuration of the k8s cluster's version and node pools' versions. To specify these

  - min_master_nodes is passthrough configuration of google_container_cluster's min_master_version, documented in https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/container_cluster#min_master_version
  - [core|notebook|dask]_nodes_version is passthrough configuration of container_node_pool's version, documented in https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/container_node_pool#version
  EOT
}

variable "notebook_nodes" {
  type = map(object({
    machine_type : string,
    min : optional(number, 0),
    max : optional(number, 20),
    labels : optional(map(string), {}),
    taints : optional(list(object({
      key : string,
      value : string,
      effect : string
    })), [])
    # Balanced disks are much faster than standard disks, and much cheaper
    # than SSD disks. It contributes heavily to how fast new nodes spin up,
    # as images being pulled takes up a lot of new node spin up time.
    # Faster disks provide faster image pulls!
    disk_type : optional(string, "pd-balanced"),
    disk_size_gb : optional(number, 100),
    disk_throughput : optional(number, null),
    disk_iops : optional(number, null),
    gpu : optional(
      object({
        enabled : optional(bool, false),
        type : optional(string, ""),
        count : optional(number, 1),
        share_gpu : optional(bool, false),
        sharing_strategy : optional(string, null),
        shared_clients_per_gpu : optional(number, 1)
      }),
      {}
    ),
    resource_labels : optional(map(string), {}),
    zones : optional(list(string), []),
    node_version : optional(string, ""),
  }))
  description = "Notebook node pools to create"
  default = {
    "n2-highmem-4" : {
      machine_type : "n2-highmem-4",
    },
    "n2-highmem-16" : {
      machine_type : "n2-highmem-16",
    },
    "n2-highmem-64" : {
      machine_type : "n2-highmem-64",
    },
  }
}

variable "dask_nodes" {
  type = map(object({
    machine_type : string,
    min : optional(number, 0),
    max : optional(number, 20),
    preemptible : optional(bool, true),
    labels : optional(map(string), {}),
    taints : optional(list(object({
      key : string,
      value : string,
      effect : string
    })), [])
    # Balanced disks are much faster than standard disks, and much cheaper
    # than SSD disks. It contributes heavily to how fast new nodes spin up,
    # as images being pulled takes up a lot of new node spin up time.
    # Faster disks provide faster image pulls!
    disk_type : optional(string, "pd-balanced"),
    disk_size_gb : optional(number, 100),
    gpu : optional(
      object({
        enabled : optional(bool, false),
        type : optional(string, ""),
        count : optional(number, 1)
      }),
      {}
    ),
    resource_labels : optional(map(string), {}),
    zones : optional(list(string), [])
    node_version : optional(string, ""),
  }))
  description = "Dask node pools to create. Defaults to n2-highmem-16 nodes. See https://github.com/2i2c-org/infrastructure/issues/2687"
  default = {
    "n2-highmem-16" : {
      min : 0,
      max : 20,
      machine_type : "n2-highmem-16"
    }
  }
}

variable "cd_sa_roles" {
  type = set(string)
  default = [
    "roles/container.admin",
    "roles/artifactregistry.writer"
  ]
  description = <<-EOT
  List of roles granted to the SA used by our CI/CD pipeline.

  We want to automatically build / push images, and deploy to
  the kubernetes cluster from CI/CD (on GitHub actions, mostly).
  A JSON key for this will be generated (with
  `terraform output -raw ci_deployer_key`) and stored in the
  repo in encrypted form.

  The default provides *full* access to the entire kubernetes
  cluster! This is dangerous, but it is unclear how to tamp
  it down.
  EOT
}

variable "region" {
  type        = string
  description = <<-EOT
  GCP Region the cluster & resources will be placed in.

  For research clusters, this should be closest to where
  your source data is.

  This does not imply that the cluster will be a regional
  cluster.
  EOT

}

variable "regional_cluster" {
  type        = bool
  default     = true
  description = <<-EOT
  Enable to have a highly available cluster with multi zonal masters

  These are more reliable, as otherwise the k8s API might have small
  outages now and then - with this set to false, the nodes serving
  the k8s API can go down periodically for upgrades.

  See https://cloud.google.com/kubernetes-engine/docs/concepts/regional-clusters
  for more information
  EOT
}


variable "zone" {
  type        = string
  description = <<-EOT
  GCP Zone the cluster & nodes will be set up in.

  Even with a regional cluster, all the cluster nodes will
  be on a single zone. NFS and supporting VMs will need to
  be in this zone as well.
  EOT
}

variable "core_node_boot_disk" {
  type = object({
    type       = optional(string, null)
    size_gb    = optional(number, 30)
    iops       = optional(number, 3000)
    throughput = optional(number, 140)
  })
  default     = {}
  description = <<-EOT
  Configure core node boot disk type.
  EOT
}

variable "core_node_machine_type" {
  type        = string
  description = <<-EOT
  Machine type to use for core nodes.

  Core nodes will always be on, and count as 'base cost'
  for a cluster. We should try to run with as few of them
  as possible.

  For single-tenant clusters, a single n2-highmem-2 node can be
  enough.
  EOT
}

variable "core_node_max_count" {
  type        = number
  default     = 5
  description = <<-EOT
  Maximum number of core nodes available.

  Core nodes can scale up to this many nodes if necessary.
  They are part of the 'base cost', should be kept to a minimum.
  This number should be small enough to prevent runaway scaling,
  but large enough to support occasional spikes for whatever reason.

  Minimum node count is fixed at 1.
  EOT
}

# TODO: remove once all clusters set this to true
variable "single_process_oom_kill" {
  type        = bool
  default     = true
  description = <<-EOT
  Enable single process OOM killing kubelet flag to restore cgroupv1 behaviour.
  EOT
}

variable "enable_network_policy" {
  type        = bool
  default     = false
  description = <<-EOT
  Enable kubernetes network policy enforcement.

  Our z2jh deploys NetworkPolicies by default - but they are
  not enforced unless enforcement is turned on here. This takes
  up some cluster resources, so we could turn it off in cases
  where we are trying to minimize base cost.

  https://cloud.google.com/kubernetes-engine/docs/how-to/network-policy
  has more information.
  EOT
}

variable "user_buckets" {
  type = map(object({
    delete_after : number,
    extra_admin_members : optional(list(string), []),
    public_access : optional(bool, false),
    usage_logs : optional(bool, false),
    uniform_bucket_level_access_only : optional(bool, false)
  }))
  default     = {}
  description = <<-EOT
  GCS Buckets to be created.

  The key for each entry will be prefixed with {var.prefix}- to form
  the name of the bucket.

  The value is a map, accepting the following keys:

  'delete_after' specifies the number of days after which any content
  in the bucket will be deleted. Set to null to not delete data.

  'extra_admin_members' describes extra identities (user groups, user accounts,
  service accounts, etc) that will have *full* access to this bucket. This
  is primarily useful for moving data into and out of buckets from outside
  the cloud. See https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_bucket_iam#member/members
  for the format this would be specified in.

  'public_access', if set to true, makes the bucket fully accessible to
  the public internet, without any authentication. This must be used with
  *extreme* care as it can explode network egress costs immensely, and
  should only be allowed on projects where 2i2c is *not* paying the cloud
  bill to be recouped later.

  'usage_logs', if set to true, will write GCS usage logs detailing
  access to objects in this GCS bucket. https://cloud.google.com/storage/docs/access-logs
  has more details. The bucket these will be written to can be determined by
  the `usage_logs_bucket` terraform output variable.

  'uniform_bucket_level_access_only', if set to true, will enforce *only*
  Uniform Bucket Level access (https://cloud.google.com/storage/docs/uniform-bucket-level-access)
  for this bucket. When enabled, all cloud bucket ACLs are disabled - only IAM
  permission policies are applied. Even though we only use IAM permission policies,
  this defaults to false to give us flexibility, as it can be *enabled* at any time
  but *can not* be disabled 90 days after enabling! Set this to true if operating
  under security restrictions that require it to be enabled.
  EOT
}

variable "filestores" {
  type = map(object({
    name_suffix : optional(string, null),
    capacity_gb : optional(number, 1024),
    tier : optional(string, "BASIC_HDD"),
    source_backup : optional(string, null),
  }))
  default = {
    "filestore" : {}
  }
  description = <<-EOT
  Deploy one or more FileStores for home directories.

  This provisions a managed NFS solution that can be mounted as
  home directories for users. If this is not enabled, a manual or
  in-cluster NFS solution must be set up.

  - name-suffix: Suffix to append to the name of the FileStore. This
      prevents name-clashing. Default: null.
  - capacity_gb: Minimum size (in GB) of Google FileStore. Minimum
      is 1024 for BASIC_HDD tier, and 2560 for BASIC_SSD tier.
      Default: 1024.
  - tier: Google FileStore service tier to use. Most likely BASIC_HDD
      (for slower home directories, min $204 / month) or BASIC_SSD (for
      faster home directories, min $768 / month). Default: BASIC_HDD.
  - source_backup: To restore from a backup, this can be set. If a
      backup has been done from the web console, this must be updated
      to match retroactively as terraform apply will otherwise lead to
      a blocked re-creation attempt.
  EOT
}

variable "enable_filestore_backups" {
  type        = bool
  default     = false
  description = <<-EOT
  Provide a Workload Identity and appropriate permissions to perform backups of
  the Filestore.

  When enabled, this will create a GCP Service Account with permissions to manage
  Filestore backups and bind it to a K8s Service Account for use in the support
  chart. An output of the appropriate annotations to apply in the support chart
  will also be provided.
  EOT
}

variable "persistent_disks" {
  type = map(object({
    size                = number
    type                = optional(string, "pd-balanced")
    name_suffix         = optional(string, null)
    disable_nfs_backups = optional(bool, false)
    max_retention_days  = optional(number, 5)
    tags                = optional(map(string), {})
  }))
  default     = {}
  description = <<-EOT
  Deploy one or more GCP Compute Disks.

  This provisions a managed compute disk that can be used by jupyterhub-home-nfs
  server to store home directories for users.

  By default, daily backups of these disks will be enabled with a max retention
  period of 5 days. To opt out, set disable_nfs_backups = true.
  EOT
}

variable "enable_node_autoprovisioning" {
  type        = bool
  default     = false
  description = <<-EOT
  Enable auto-provisioning of nodes based on workload
  EOT
}

// Defaults for the below variables are taken from the original Pangeo cluster setup
// https://github.com/pangeo-data/pangeo-cloud-federation/blob/d051d1829aeb303d321dd483450146891f67a93c/deployments/gcp-uscentral1b/Makefile#L25
variable "min_memory" {
  type        = number
  default     = 1
  description = <<-EOT
  When auto-provisioning nodes, this is the minimum amount of memory the nodes
  should allocate in GB.

  Default = 1 GB
  EOT
}

variable "max_memory" {
  type        = number
  default     = 5200
  description = <<-EOT
  When auto-provisioning nodes, this is the minimum amount of memory the nodes
  should allocate in GB.

  Default = 5200 GB
  EOT
}

variable "min_cpu" {
  type        = number
  default     = 1
  description = <<-EOT
  When auto-provisioning nodes, this is the minimum number of cores in the
  cluster to which the cluster can scale.

  Default = 1 CPU
  EOT
}

variable "max_cpu" {
  type        = number
  default     = 1000
  description = <<-EOT
  When auto-provisioning nodes, this is the minimum number of cores in the
  cluster to which the cluster can scale.

  Default = 1000
  EOT
}

variable "hub_cloud_permissions" {
  type = map(
    object({
      allow_access_to_external_requester_pays_buckets : optional(bool, false),
      bucket_admin_access : set(string),
      bucket_readonly_access : optional(set(string), []),
      hub_namespace : string
    })
  )
  default     = {}
  description = <<-EOT
  Map of cloud permissions given to a particular hub

  Key is name of the hub namespace in the cluster, and values are particular
  permissions users running on those hubs should have. Currently supported are:

  1. allow_access_to_external_requester_pays_buckets: Allow code running in user servers from this
     hub to identify as coming from this particular GCP project when accessing GCS buckets in other projects
     marked as 'Requester Pays'. In this case, the egress costs will
     be borne by the project *containing the hub*, rather than the project *containing the bucket*.
     Egress costs can get quite expensive, so this is 'opt-in'.
  2. bucket_admin_access: List of GCS storage buckets that users on this hub should have read
     and write permissions for.
  EOT
}

variable "container_repos" {
  type        = list(any)
  default     = []
  description = <<-EOT
  A list of container repositories to create in Google Artifact Registry to store Docker
  images. Each entry is the name of the hub namespace in the cluster. If deploying a
  BinderHub, definitely add the namespace here so that there is somewhere to push the
  repo2docker-built images to.
  EOT
}

variable "enable_logging" {
  type        = bool
  default     = true
  description = <<-EOT
  Conditionally enable usage logs to be written to a bucket. This is generally a
  useful feature so is OPT-OUT.

  When true, a bucket for storing usage logs is created with the appropriate
  access policy.
  EOT
}

// https://github.com/2i2c-org/k8s-autoscaler-plugins
variable "enable_k8s_autoscaler_plugins" {
  type        = bool
  default     = false
  description = <<-EOT
  Conditionally enable k8s autoscaler plugins to scale nodes ahead of time.
  EOT
}