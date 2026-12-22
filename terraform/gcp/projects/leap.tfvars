prefix     = "leap"
project_id = "leap-pangeo"
# core_node_machine_type is set to n2-highmem-4 instead of n2-highmem-2 because
# prometheus requires more memory than a n2-highmem-2 can provide.
core_node_machine_type  = "n2-highmem-4"
single_process_oom_kill = false

# Cloud costs for this project are not passed through by 2i2c
budget_alert_enabled = false
billing_account_id   = ""

k8s_versions = {
  min_master_version : "1.37.3-gke.1094000",
  core_nodes_version : "1.37.3-gke.1094000",
  notebook_nodes_version : "1.37.3-gke.1094000",
  dask_nodes_version : "1.37.3-gke.1094000",
}

# GPUs not available in us-central1-b
zone   = "us-central1-c"
region = "us-central1"

# Multi-tenant cluster, network policy is required to enforce separation between hubs
enable_network_policy = true

# No filestore. Decommissioned in https://github.com/2i2c-org/infrastructure/issues/5476
filestores = {}

persistent_disks = {
  "staging" = {
    size        = 1 # in GB
    name_suffix = "staging"
  },
  "prod" = {
    size        = 4650 # in GB
    name_suffix = "prod"
  }
}

user_buckets = {
  "scratch-staging" : {
    "delete_after" : 7,
    "extra_admin_members" : [],
    "usage_logs" : true,
  },
  "scratch" : {
    "delete_after" : 7,
    "extra_admin_members" : [],
    "usage_logs" : true,
  }
  # For https://github.com/2i2c-org/infrastructure/issues/1230#issuecomment-1278183441
  "persistent" : {
    "delete_after" : null,
    "extra_admin_members" : ["group:leap-persistent-bucket-writers@googlegroups.com"],
    "usage_logs" : true,
  },
  "persistent-staging" : {
    "delete_after" : null,
    "extra_admin_members" : ["group:leap-persistent-bucket-writers@googlegroups.com"],
    "usage_logs" : true,
  }
  # For https://github.com/2i2c-org/infrastructure/issues/1230#issuecomment-1278183441
  "persistent-ro" : {
    "delete_after" : null,
    "extra_admin_members" : ["group:leap-persistent-bucket-writers@googlegroups.com"],
    "usage_logs" : true,
    "uniform_bucket_level_access_only" : true, # cannot change after 90 days
  },
  "persistent-ro-staging" : {
    "delete_after" : null,
    "extra_admin_members" : ["group:leap-persistent-bucket-writers@googlegroups.com"],
    "usage_logs" : true,
    "uniform_bucket_level_access_only" : true, # cannot change after 90 days
  }
}

hub_cloud_permissions = {
  "staging" : {
    allow_access_to_external_requester_pays_buckets : true,
    bucket_admin_access : ["scratch-staging", "persistent-staging"],
    bucket_readonly_access : ["persistent-ro-staging"],
    hub_namespace : "staging"
  },
  "prod" : {
    allow_access_to_external_requester_pays_buckets : true,
    bucket_admin_access : ["scratch", "persistent"],
    bucket_readonly_access : ["persistent-ro"],
    hub_namespace : "prod"
  }
}

# Setup notebook node pools
notebook_nodes = {
  "n2-highmem-4" : {
    machine_type : "n2-highmem-4",
  },
  # To be deleted when empty
  "n2-highmem-16-a" : {
    min : 1,
    max : 30,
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
      "us-central1-c",
      "us-central1-a",
      "us-central1-b",
      "us-central1-f"
    ],
    labels : {
      "2i2c-node-like" : "n2-highmem-16"
    },
  },

  "n2-highmem-16-b" : {
    # A minimum of one is configured for LEAP to ensure quick startups at all
    # time. Cost is not a greater concern than optimizing startup times.
    min : 1,
    max : 30,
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
      "us-central1-c",
      "us-central1-a",
      "us-central1-b",
      "us-central1-f"
    ],
    labels : {
      "2i2c-node-like" : "n2-highmem-16"
    },
  }

  "n4-highmem-16" : {
    min : 0,
    max : 30,
    machine_type : "n4-highmem-16",
    disk_type : "hyperdisk-balanced",
    zones : [
      # For now, risk higher costs in order to find more nodes
      "us-central1-c",
      "us-central1-a",
      "us-central1-b",
      "us-central1-f"
    ],
    labels : {
      "2i2c-node-like" : "n2-highmem-16"
    },
    node_version : "1.35.3-gke.1943000",
    taints : [
      # Prevent new pods from scheduling here.
      {
        key : "manual-phaseout"
        value : "noop"
        effect : "NO_SCHEDULE"
      }
    ],
  },
  "n4-highmem-16-c" : {
    min : 0,
    max : 30,
    machine_type : "n4-highmem-16",
    disk_type : "hyperdisk-balanced",
    zones : [
      # For now, risk higher costs in order to find more nodes
      "us-central1-c",
      "us-central1-a",
      "us-central1-b",
      "us-central1-f"
    ],
    labels : {
      "2i2c-node-like" : "n2-highmem-16"
    },
  },
  "n2-highmem-64" : {
    machine_type : "n2-highmem-64"
    zones : [
      # For now, risk higher costs in order to find more nodes
      "us-central1-c",
      "us-central1-a",
      "us-central1-b",
      "us-central1-f"
    ]
  },
  "gpu-t4" : {
    min : 0,
    max : 15,
    machine_type : "n1-standard-8",
    gpu : {
      enabled : true,
      type : "nvidia-tesla-t4",
      count : 1
    },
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
      # Get GPUs wherever they are available, as sometimes a single
      # zone might be out of GPUs.
      "us-central1-a",
      "us-central1-b",
      "us-central1-c",
      "us-central1-f"
    ]
  },
  "gpu-t4-a" : {
    min : 0,
    max : 15,
    machine_type : "n1-standard-8",
    gpu : {
      enabled : true,
      type : "nvidia-tesla-t4",
      count : 1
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
  "gpu-l4-a" : {
    min : 0,
    max : 10,
    machine_type : "g2-standard-4",
    gpu : {
      enabled : true,
      type : "nvidia-l4",
      count : 1
    },
    zones : [
      # Get GPUs wherever they are available, as sometimes a single
      # zone might be out of GPUs.
      "us-central1-a",
      "us-central1-b",
      "us-central1-c",
    ]
  },
  "gpu-a100-a" : {
    min : 0,
    max : 10,
    machine_type : "a2-highgpu-1g",
    gpu : {
      enabled : true,
      type : "nvidia-tesla-a100",
      count : 1
    },
    zones : [
      # Get GPUs wherever they are available, as sometimes a single
      # zone might be out of GPUs.
      "us-central1-a",
      "us-central1-b",
      "us-central1-c",
      "us-central1-f",
    ]
}, }

dask_nodes = {
  "n2-highmem-16" : {
    min : 0,
    max : 50,
    # Disable preemptive nodes for dask so we can remove possible complications
    # on why some dask computations are dying off.
    # See https://github.com/2i2c-org/infrastructure/issues/2396
    preemptible : false,
    machine_type : "n2-highmem-16"
  },
}

container_repos = [
  "imagebuilding",
]
