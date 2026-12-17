region                 = "us-west-2"
cluster_name           = "nmfs-openscapes"
cluster_nodes_location = "us-west-2b"

default_budget_alert = {
  "enabled" : false,
}

enable_jupyterhub_cost_monitoring = true
enable_jupyterhub_cost_tags       = true

disable_cluster_wide_filestore = true
ebs_volumes = {
  "staging" = {
    size = 1
    type = "gp3"

  },
  "prod" = {
    size = 512
    type = "gp3"

  },
  "workshop" = {
    size = 200
    type = "gp3"

  },
}
enable_nfs_backup = true

user_buckets = {
  "scratch-staging" : {
    "delete_after" : 7,
    "hub_name" : "staging",
  },
  "scratch" : {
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
  "persistent" : {
    "hub_name" : "prod",
  },
  "persistent-workshop" : {
    "delete_after" : null,
    "hub_name" : "workshop",
  },
  "scratch-noaa-only" : {
    "delete_after" : 7,
    "hub_name" : "noaa-only",
  },
  "prod-homedirs-archive" : {
    "archival_storageclass_after" : 3,
    "delete_after" : 185,
  }
}

hub_cloud_permissions = {
  "staging" : {
    bucket_admin_access : ["scratch-staging", "persistent-staging"],
  },
  "prod" : {
    bucket_admin_access : ["scratch", "persistent"],
  },
  "workshop" : {
    bucket_admin_access : [
      "scratch-workshop",
      "persistent-workshop",
    ],
  },
  "noaa-only" : {
    bucket_admin_access : ["scratch-noaa-only"],
  },
}
