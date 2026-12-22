prefix                 = "awi-ciroh"
project_id             = "ciroh-jupyterhub-423218"
zone                   = "us-central1-b"
region                 = "us-central1"
core_node_machine_type = "n2-highmem-4"
enable_network_policy  = true
enable_logging         = false

enable_filestore_backups = true
filestores               = {}

single_process_oom_kill = false

persistent_disks = {
  "staging" = {
    size        = 165 # in GiB
    name_suffix = "staging"
  }
  "prod" = {
    size        = 2965 # in GiB
    name_suffix = "prod"
  }
}

# Cloud costs for this project are not passed through by 2i2c
budget_alert_enabled = false
billing_account_id   = ""

k8s_versions = {
  min_master_version : "1.37.3-gke.1094000",
  core_nodes_version : "1.37.3-gke.1094000",
  notebook_nodes_version : "1.37.3-gke.1094000",
  dask_nodes_version : "1.37.3-gke.1094000",
}

user_buckets = {
  "scratch-staging" : {
    "delete_after" : 7,
    "uniform_bucket_level_access_only" : true
  },
  "scratch" : {
    "delete_after" : 7,
    "uniform_bucket_level_access_only" : true
  },
  "persistent-staging" : {
    "delete_after" : null,
    "uniform_bucket_level_access_only" : true
  },
  "persistent" : {
    "delete_after" : null,
    "uniform_bucket_level_access_only" : true
  }
}

# Setup notebook node pools
notebook_nodes = {
  "n2-highmem-4" : {
    machine_type : "n2-highmem-4",
    zones : [
      # For now, risk higher costs in order to find more nodes
      "us-central1-b",
      "us-central1-a",
      "us-central1-c",
      "us-central1-f"
    ]
  },
  "n2-highmem-16" : {
    machine_type : "n2-highmem-16",
    zones : [
      # For now, risk higher costs in order to find more nodes
      "us-central1-b",
      "us-central1-a",
      "us-central1-c",
      "us-central1-f"
    ]
  },
  "n2-highmem-16-a" : {
    machine_type : "n2-highmem-16",
    node_version : "1.35.3-gke.1943000",
    taints : [
      # Prevent new pods from scheduling here.
      {
        key : "manual-phaseout"
        value : "noop"
        effect : "NO_SCHEDULE"
      }
    ],
    zones : [
      # For now, risk higher costs in order to find more nodes
      "us-central1-b",
      "us-central1-a",
      "us-central1-c",
      "us-central1-f"
    ]
  },
  "n2-highmem-64" : {
    machine_type : "n2-highmem-64",
  },
  "n2-standard-16" : {
    machine_type : "n2-standard-16",
  },
  "n2-standard-64" : {
    machine_type : "n2-standard-64",
  },
  "gpu-t4" : {
    min : 0,
    max : 10,
    machine_type : "n1-highmem-8",
    gpu : {
      enabled : true,
      type : "nvidia-tesla-t4",
      count : 1,
    },
    zones : [
      # Get GPUs wherever they are available, as sometimes a single
      # zone might be out of GPUs.
      "us-central1-a",
      "us-central1-b",
      "us-central1-c",
      "us-central1-f"
    ]
  },
}

# FIXME: Uncomment requester pays lines and add bucket names to admin access
#        once bucket access policy restriction has been lifted from the project
hub_cloud_permissions = {
  "staging" : {
    bucket_admin_access : ["scratch-staging", "persistent-staging"],
    hub_namespace : "staging"
  },
  "prod" : {
    bucket_admin_access : ["scratch", "persistent"],
    hub_namespace : "prod"
  }
}

container_repos = []
