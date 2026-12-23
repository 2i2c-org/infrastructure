prefix     = "pilot-hubs"
project_id = "two-eye-two-see"

zone             = "us-central1-b"
region           = "us-central1"
regional_cluster = false

billing_account_id = "0157F7-E3EA8C-25AC3C"

k8s_versions = {
  # NOTE: This isn't a regional cluster / highly available cluster, when
  #       upgrading the control plane, there will be ~5 minutes of k8s not being
  #       available making new server launches error etc.
  min_master_version : "1.37.3-gke.1094000",
  core_nodes_version : "1.37.3-gke.1094000",
  notebook_nodes_version : "1.37.3-gke.1094000",
  dask_nodes_version : "1.37.3-gke.1094000",
}

core_node_machine_type = "n2-highmem-2"
enable_network_policy  = true

# Explicitly disabling filestores in favour of persistent disks
filestores = {}

persistent_disks = {
  "staging" = {
    size        = 5 # in GB
    name_suffix = "staging"
  },
}

# We are exclusively using this cluster for testing
# One node is generally enough
notebook_nodes = {
  "n2-highmem-4" : {
    min : 0,
    max : 1,
    machine_type : "n2-highmem-4",
  },
  "n2-highmem-16" : {
    min : 0,
    max : 1,
    machine_type : "n2-highmem-16",
  },
  "n2-highmem-64" : {
    min : 0,
    max : 1,
    machine_type : "n2-highmem-64",
  }
}

dask_nodes = {}

user_buckets = {}

hub_cloud_permissions = {}

container_repos = []
