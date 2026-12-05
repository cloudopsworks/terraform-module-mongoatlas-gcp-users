##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

mock_provider "google" {}
mock_provider "google-beta" {}
mock_provider "random" {}
mock_provider "time" {}

mock_provider "mongodbatlas" {
  mock_data "mongodbatlas_advanced_cluster" {
    defaults = {
      connection_strings = {
        standard         = "mongodb://localhost/?replicaSet=mock"
        standard_srv     = "mongodb+srv://localhost/?replicaSet=mock"
        private          = ""
        private_srv      = ""
        private_endpoint = []
      }
    }
  }
}

variables {
  name_prefix  = "db"
  project_id   = "123456789012345678901234"
  project_name = "Test_Atlas"
  spoke_def    = "005"
  org = {
    organization_name = "example"
    organization_unit = "Operations"
    environment_name  = "QA"
    environment_type  = "test"
  }
  users = {
    app = {
      roles = [{ role_name = "read", database_name = "test" }]
      connection_strings = {
        enabled = true
        cluster = "test-cluster"
      }
    }
    explicit = {
      name_prefix = null
      username    = "existing-name"
      roles       = [{ role_name = "read", database_name = "test" }]
      connection_strings = {
        enabled = true
        cluster = "test-cluster"
      }
    }
    prefixed = {
      name_prefix = "custom"
      roles       = [{ role_name = "read", database_name = "test" }]
      connection_strings = {
        enabled = true
        cluster = "test-cluster"
      }
    }
  }
}

run "legacy_region_preserves_existing_identities" {
  command = plan

  override_data {
    target = data.google_client_config.current
    values = { region = "abc-central-123" }
  }

  assert {
    condition = (
      output.users.app.username == "db-ope-qa-test-005-abcce123-app" &&
      output.users.explicit.username == "existing-name" &&
      output.users.prefixed.username == "custom-ope-qa-test-005-abcce123-prefixed"
    )
    error_message = "The Atlas usernames that the old region format supported must be preserved."
  }

  assert {
    condition = (
      google_secret_manager_secret.atlas_cred["app"].secret_id == "-operations-qa-test-mongodbatlas-test-atlas-app" &&
      google_secret_manager_secret.atlas_conn_string["app"].secret_id == "-operations-qa-test-mongodbatlas-test-atlas-app-conn-string" &&
      google_secret_manager_secret.atlas_cred["app"].labels["mongodb-username"] == output.users.app.username &&
      google_secret_manager_secret.atlas_conn_string["app"].labels["mongodb-username"] == output.users.app.username
    )
    error_message = "Existing GCP secret keys, IDs, and their Atlas identity labels must not change."
  }
}

run "gcp_regions_support_implicit_and_explicit_usernames" {
  command = plan

  override_data {
    target = data.google_client_config.current
    values = { region = "us-central1" }
  }

  assert {
    condition = (
      output.users.app.username == "db-ope-qa-test-005-usce-app" &&
      output.users.explicit.username == "existing-name" &&
      output.users.prefixed.username == "custom-ope-qa-test-005-usce-prefixed"
    )
    error_message = "The pinned core must handle ordinary two-component GCP regions without changing explicit usernames."
  }
}
