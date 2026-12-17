region                 = "us-west-2"
cluster_name           = "reflective"
cluster_nodes_location = "us-west-2a"

enable_jupyterhub_cost_monitoring = true

enable_efs_backup = false
enable_nfs_backup = true
ebs_volumes = {
  "staging" = {
    size = 100 # in GB
    type = "gp3"

  },
  "prod" = {
    size        = 530 # in GB
    type        = "gp3"
    name_suffix = "prod"
    throughput  = 250 # Double the throughput, as we kept getting alerts for throughput consistently
    tags        = { "2i2c:hub-name" : "prod" }
  },
  "workshop" = {
    size = 100 # in GB
    type = "gp3"

  }
}

user_buckets = {
  "scratch-staging" : {
    "delete_after" : 7,
    "hub_name" : "staging",
  },
  "scratch-prod" : {
    "delete_after" : 7,
    "hub_name" : "prod",
  },
  "scratch-workshop" : {
    "delete_after" : 7,
    "hub_name" : "workshop",
  },
  "persistent-staging" : {
    "hub_name" : "staging",
  },
  "persistent-prod" : {
    "hub_name" : "prod",
  },
  "persistent-prod-large" : {
    "hub_name" : "prod",
  },
  "persistent-workshop" : {
    "hub_name" : "workshop",
  },
}

hub_cloud_permissions = {
  "staging" : {
    bucket_admin_access : ["scratch-staging", "persistent-staging"],
  },
  "prod" : {
    bucket_admin_access : ["scratch-prod", "persistent-prod", "persistent-prod-large"],
    max_session_duration : 43200 # 12h
  },
  "workshop" : {
    bucket_admin_access : ["scratch-workshop", "persistent-workshop"],
  },
}
