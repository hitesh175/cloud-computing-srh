# One row per event, and the daily exec table (ADR 003 and ADR 004).

# Pub/Sub delivers at least once, and carriers send some events twice, so
# air_events_raw can hold the same event more than once. This view keeps the
# first copy of each event_id and turns the JSON into columns.
resource "google_bigquery_table" "air_events" {
  dataset_id          = var.dataset_id
  table_id            = "air_events"
  deletion_protection = false
  description         = "Air events, one row per event_id, read from air_events_raw"

  view {
    use_legacy_sql = false
    query          = <<-SQL
      SELECT
        JSON_VALUE(data, '$.event_id') AS event_id,
        JSON_VALUE(data, '$.shipment_id') AS shipment_id,
        JSON_VALUE(data, '$.shipper_id') AS shipper_id,
        JSON_VALUE(data, '$.event_type') AS event_type,
        TIMESTAMP(JSON_VALUE(data, '$.event_time')) AS event_time,
        JSON_VALUE(data, '$.location') AS location,
        JSON_VALUE(data, '$.carrier') AS carrier,
        SAFE_CAST(JSON_VALUE(data, '$.delay_hours') AS FLOAT64) AS delay_hours,
        publish_time
      FROM `${var.project_id}.${var.dataset_id}.${google_bigquery_table.air_events_raw.table_id}`
      WHERE JSON_VALUE(data, '$.event_id') IS NOT NULL
      QUALIFY ROW_NUMBER() OVER (
        PARTITION BY JSON_VALUE(data, '$.event_id')
        ORDER BY publish_time
      ) = 1
    SQL
  }

  labels = local.labels
}

# The scheduled query runs as its own service account, not as me.
resource "google_project_service" "data_transfer" {
  service            = "bigquerydatatransfer.googleapis.com"
  disable_on_destroy = false
}

resource "google_service_account" "exec_query" {
  account_id   = "exec-table-query"
  display_name = "Runs the daily exec table query"
}

resource "google_project_iam_member" "exec_query_roles" {
  for_each = toset([
    "roles/bigquery.jobUser",
    "roles/bigquery.dataEditor",
  ])
  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.exec_query.email}"
}

# The Data Transfer service agent needs to act as that service account.
resource "google_service_account_iam_member" "transfer_agent_acts_as" {
  service_account_id = google_service_account.exec_query.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = "serviceAccount:service-${data.google_project.this.number}@gcp-sa-bigquerydatatransfer.iam.gserviceaccount.com"
  depends_on         = [google_project_service.data_transfer]
}

# Once a day, the same reliability.sql logic over the air events: for each
# carrier and arrival day, how many shipments arrived and how many reported
# a delay on the way. The table is rebuilt from scratch every run.
resource "google_bigquery_data_transfer_config" "exec_table" {
  display_name           = "Daily exec table: carrier reliability"
  location               = var.region
  data_source_id         = "scheduled_query"
  schedule               = "every day 05:00"
  destination_dataset_id = var.dataset_id
  service_account_name   = google_service_account.exec_query.email

  params = {
    destination_table_name_template = "exec_reliability"
    write_disposition               = "WRITE_TRUNCATE"
    query                           = <<-SQL
      WITH arrivals AS (
        SELECT carrier, shipment_id, DATE(event_time) AS arrival_date
        FROM `${var.project_id}.${var.dataset_id}.air_events`
        WHERE event_type = 'ARRIVED'
      ),
      delayed AS (
        SELECT DISTINCT shipment_id
        FROM `${var.project_id}.${var.dataset_id}.air_events`
        WHERE event_type = 'DELAYED'
      )
      SELECT
        a.carrier,
        a.arrival_date,
        COUNT(DISTINCT a.shipment_id) AS shipments_arrived,
        COUNT(DISTINCT d.shipment_id) AS shipments_delayed,
        ROUND((COUNT(DISTINCT a.shipment_id) - COUNT(DISTINCT d.shipment_id)) * 1.0
          / COUNT(DISTINCT a.shipment_id), 3) AS on_time_share
      FROM arrivals AS a
      LEFT JOIN delayed AS d ON a.shipment_id = d.shipment_id
      GROUP BY a.carrier, a.arrival_date
    SQL
  }

  depends_on = [
    google_project_service.data_transfer,
    google_project_iam_member.exec_query_roles,
    google_service_account_iam_member.transfer_agent_acts_as,
    google_bigquery_table.air_events,
  ]
}
