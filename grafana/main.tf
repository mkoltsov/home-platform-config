locals {
  selector = "{instance=${jsonencode(var.scrape_instance)},job=${jsonencode(var.scrape_job)}}"
  datasource = {
    uid  = var.datasource_uid
    type = "prometheus"
  }
  expected  = "max by(source) (home_perimeter_source_expected${local.selector})"
  last_good = "max by(source) (home_perimeter_source_last_complete_timestamp_seconds${local.selector})"
  max_age   = "max by(source) (home_perimeter_source_max_age_seconds${local.selector})"
  coverage  = "max by(source) (home_perimeter_source_coverage${local.selector})"
  findings  = "sum(home_perimeter_findings${local.selector}) or vector(0)"
  gaps      = <<-PROMQL
    count(
      (${local.expected} == 1 and on(source) (
        (time() - ${local.last_good} > on(source) ${local.max_age})
        or (${local.last_good} == 0)
        or (${local.coverage} == 0)
      ))
      or ((${local.expected} == 1) unless on(source) ${local.last_good})
      or ((${local.expected} == 1) unless on(source) ${local.max_age})
      or ((${local.expected} == 1) unless on(source) ${local.coverage})
    )
    or absent(home_perimeter_source_expected${local.selector})
    or vector(0)
  PROMQL

  panels = [
    {
      title  = "Findings by kind"
      expr   = "home_perimeter_findings${local.selector}"
      legend = "{{kind}}"
      unit   = "short"
    },
    {
      title  = "Age of last complete observation"
      expr   = "time() - (home_perimeter_source_last_complete_timestamp_seconds${local.selector} > 0)"
      legend = "{{source}}"
      unit   = "s"
    },
    {
      title  = "Expected sources with a coverage gap"
      expr   = local.gaps
      legend = "Sources"
      unit   = "short"
    }
  ]
  alerts = {
    findings = {
      uid   = "home-perimeter-findings"
      name  = "Home perimeter findings present"
      query = local.findings
      delay = "4m"
    }
    coverage = {
      uid   = "home-perimeter-coverage"
      name  = "Home perimeter coverage gap"
      query = local.gaps
      delay = "6m"
    }
  }
}

resource "grafana_folder" "perimeter" {
  uid   = "home-perimeter"
  title = "Home perimeter"
}

resource "grafana_dashboard" "perimeter" {
  folder = grafana_folder.perimeter.uid
  config_json = jsonencode({
    uid           = "home-perimeter-overview"
    title         = "Home perimeter"
    schemaVersion = 39
    timezone      = "browser"
    refresh       = "2m"
    time          = { from = "now-24h", to = "now" }
    panels = [
      for index, panel in local.panels : {
        id         = index + 1
        type       = "timeseries"
        title      = panel.title
        datasource = local.datasource
        gridPos    = { h = 8, w = 24, x = 0, y = 8 * index }
        fieldConfig = {
          defaults  = { unit = panel.unit, min = 0 }
          overrides = []
        }
        targets = [{
          datasource   = local.datasource
          expr         = panel.expr
          legendFormat = panel.legend
          refId        = "A"
        }]
      }
    ]
  })
}

resource "grafana_rule_group" "perimeter" {
  name             = "Home perimeter"
  folder_uid       = grafana_folder.perimeter.uid
  interval_seconds = 120

  dynamic "rule" {
    for_each = local.alerts
    content {
      uid            = rule.value.uid
      name           = rule.value.name
      for            = rule.value.delay
      condition      = "B"
      no_data_state  = "NoData"
      exec_err_state = "Error"
      is_paused      = !var.enable_paging

      labels = {
        service  = "home-perimeter"
        category = rule.key
      }

      notification_settings {
        contact_point = var.contact_point
      }

      data {
        ref_id         = "A"
        datasource_uid = var.datasource_uid
        relative_time_range {
          from = 600
          to   = 0
        }
        model = jsonencode({
          datasource    = local.datasource
          expr          = rule.value.query
          instant       = true
          range         = false
          intervalMs    = 120000
          maxDataPoints = 43200
          refId         = "A"
        })
      }

      data {
        ref_id         = "B"
        datasource_uid = "-100"
        relative_time_range {
          from = 0
          to   = 0
        }
        model = jsonencode({
          datasource = { type = "__expr__", uid = "-100" }
          conditions = [{
            evaluator = { type = "gt", params = [0] }
            operator  = { type = "and" }
            query     = { params = ["A"] }
            reducer   = { type = "last", params = [] }
            type      = "query"
          }]
          refId = "B"
          type  = "classic_conditions"
        })
      }
    }
  }
}
