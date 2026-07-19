###############################################################################
# Resource Explorer index (keystone)
#
# Singleton per account per Region: only one index (LOCAL or AGGREGATOR) may
# exist in this Region, and only one AGGREGATOR index may exist across the
# entire account, in any Region. `type` is FORCE-NEW — changing it destroys and
# recreates the index (and, transitively, every view that depends on it).
###############################################################################

resource "aws_resourceexplorer2_index" "this" {
 type = var.type

 timeouts {
 create = var.timeouts.create
 update = var.timeouts.update
 delete = var.timeouts.delete
 }

 tags = var.tags
}

###############################################################################
# Resource Explorer views (optional child collection)
#
# for_each over a map keyed by a stable name. Secure default: default_view is
# false unless explicitly requested per view, so wiring this module never
# silently changes the account-wide default search scope. depends_on is
# explicit because the view has no attribute-level reference to the index
# (CreateView only requires an index to already exist in the Region — Terraform
# cannot infer that ordering from the resource arguments alone).
###############################################################################

resource "aws_resourceexplorer2_view" "this" {
 for_each = var.views

 name = coalesce(each.value.name, each.key)
 default_view = each.value.default_view
 scope = try(each.value.scope, null)

 dynamic "filters" {
 for_each = each.value.filters != null ? [each.value.filters]: []
 content {
 filter_string = filters.value.filter_string
 }
 }

 dynamic "included_property" {
 for_each = each.value.included_properties
 content {
 name = included_property.value
 }
 }

 tags = merge(var.tags, try(each.value.tags, {}))

 depends_on = [aws_resourceexplorer2_index.this]
}
