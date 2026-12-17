region                 = "us-west-2"
cluster_name           = "nasa-cryo"
cluster_nodes_location = "us-west-2a"

enable_jupyterhub_cost_monitoring = true

# Don't register cost tags (handled by CloudBank)
enable_jupyterhub_cost_tags = false
default_budget_alert = {
  "enabled" : false
}

# Specify our external cost tags
external_cost_tags = {
  cluster_name : "Project",
  hub_name : "SubProject",
  purpose : "Group",
}

ebs_volumes = {
  "staging" = {
    size = 1
    type = "gp3"

  },
  "prod" = {
    size       = 5600
    type       = "gp3"
    throughput = 375 # Triple the throughput, handling alerts for exceeding throughput consistently

  }
}
enable_nfs_backup = true

user_buckets = {
  "scratch-staging" : {
    "delete_after" : 7,
    "hub_name" : "staging"
  },
  "scratch" : {
    "delete_after" : 7,
    "hub_name" : "prod"
  },
  # For https://2i2c.freshdesk.com/a/tickets/847
  "persistent-staging" : {
    "delete_after" : null,
    "hub_name" : "staging"
  },
  "persistent" : {
    "delete_after" : null,
    "hub_name" : "prod"
  },
}

hub_cloud_permissions = {
  "staging" : {
    bucket_admin_access : ["scratch-staging", "persistent-staging"],
    # Provides readonly requestor-pays access to usgs-landsat bucket,
    # veda bucket (https://2i2c.freshdesk.com/a/tickets/1547) and sliderule
    # bucket (https://2i2c.freshdesk.com/a/tickets/1508).
    # FIXME: We should find a way to allow access to *all* requester pays
    # buckets, without having to explicitly list them. However, we don't want
    # to give access to all *internal* s3 buckets willy-nilly - this can be
    # a massive security hole, especially if terraform state is also here.
    # As a temporary measure, we allow-list buckets here.
    extra_iam_policy : <<-EOT
      {
        "Version": "2012-10-17",
        "Statement": [
            {
                "Effect": "Allow",
                "Action": [
                    "s3:*"
                ],
                "Resource": [
                  "arn:aws:s3:::usgs-landsat",
                  "arn:aws:s3:::usgs-landsat/*",
                  "arn:aws:s3:::sliderule-public",
                  "arn:aws:s3:::sliderule-public/*",
                  "arn:aws:s3:::veda-data-store",
                  "arn:aws:s3:::veda-data-store/*",
                  "arn:aws:s3:::veda-data-store-staging",
                  "arn:aws:s3:::veda-data-store-staging/*",
                  "arn:aws:s3:::ghgc-data-store",
                  "arn:aws:s3:::ghgc-data-store/*"

                ]
            },
            {
                "Effect": "Allow",
                "Action": "lambda:InvokeFunction",
                "Resource": "arn:aws:lambda:us-west-2:429435741471:function:process-morton-cell"
            }
        ]
      }
    EOT
  },
  "prod" : {
    bucket_admin_access : ["scratch", "persistent"],
    # Provides readonly requestor-pays access to usgs-landsat bucket
    # FIXME: We should find a way to allow access to *all* requester pays
    # buckets, without having to explicitly list them. However, we don't want
    # to give access to all *internal* s3 buckets willy-nilly - this can be
    # a massive security hole, especially if terraform state is also here.
    # As a temporary measure, we allow-list buckets here.
    extra_iam_policy : <<-EOT
      {
        "Version": "2012-10-17",
        "Statement": [
            {
                "Effect": "Allow",
                "Action": [
                    "s3:*"
                ],
                "Resource": [
                  "arn:aws:s3:::usgs-landsat",
                  "arn:aws:s3:::usgs-landsat/*",
                  "arn:aws:s3:::sliderule-public",
                  "arn:aws:s3:::sliderule-public/*",
                  "arn:aws:s3:::veda-data-store",
                  "arn:aws:s3:::veda-data-store/*",
                  "arn:aws:s3:::veda-data-store-staging",
                  "arn:aws:s3:::veda-data-store-staging/*",
                  "arn:aws:s3:::ghgc-data-store",
                  "arn:aws:s3:::ghgc-data-store/*"
                ]
            },
            {
                "Effect": "Allow",
                "Action": "lambda:InvokeFunction",
                "Resource": "arn:aws:lambda:us-west-2:429435741471:function:process-morton-cell"
            }
        ]
      }
    EOT
  },
}
