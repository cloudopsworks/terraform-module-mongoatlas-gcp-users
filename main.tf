##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

locals {
  # Preserve implicit usernames for regions the old child could evaluate.
  # Ordinary GCP regions (such as us-central1) use the current child format.
  atlas_region_parts = split("-", data.google_client_config.current.region)
  legacy_atlas_region = data.google_client_config.current.region == "" ? "" : try(format("%s%s%s",
    lower(local.atlas_region_parts[0]),
    lower(substr(local.atlas_region_parts[1], 0, 2)),
    lower(local.atlas_region_parts[2]),
  ), null)
  atlas_identity_prefix = format("%s-%s-%s-%s",
    substr(lower(var.org.organization_unit), 0, 3),
    substr(lower(var.org.environment_name), 0, 3),
    substr(lower(replace(var.org.environment_type, "-", "")), 0, 4),
    var.spoke_def,
  )
  atlas_users = {
    for key, user in var.users : key => merge(local.legacy_atlas_region == null || can(user.username) ? {} : {
      username = format("%s-%s-%s-%s", try(user.name_prefix, var.name_prefix), local.atlas_identity_prefix, local.legacy_atlas_region, key)
    }, user)
  }
}

module "mongoatlas_users" {
  source = "git::https://github.com/cloudopsworks/terraform-module-mongoatlas-users.git?ref=v1.4.10"

  is_hub     = var.is_hub
  spoke_def  = var.spoke_def
  org        = var.org
  extra_tags = var.extra_tags

  name_prefix              = var.name_prefix
  project_id               = var.project_id
  project_name             = var.project_name
  users                    = local.atlas_users
  hoop                     = var.hoop
  force_reset              = var.force_reset
  password_rotation_period = var.password_rotation_period
  region                   = data.google_client_config.current.region
}
