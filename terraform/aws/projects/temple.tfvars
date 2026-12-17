region                 = "us-west-2"
cluster_name           = "temple"
cluster_nodes_location = "us-west-2a"

enable_nfs_backup = true

filestores = {}

ebs_volumes = {
  "staging" = {
    size = 1
    type = "gp3"

  },
  "advanced" = {
    size = 100 # in GB
    type = "gp3"

  },
  "prod" = {
    size = 2185 # in GB
    type = "gp3"

  },
  "research" = {
    size = 100 # in GB
    type = "gp3"

  },
}

enable_jupyterhub_cost_monitoring = true

user_buckets = {
  "scratch-research" : {
    "delete_after" : 7,
    "hub_name" : "research",
  },
}
