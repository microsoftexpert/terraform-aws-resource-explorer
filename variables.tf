###############################################################################
# Identity
###############################################################################

variable "type" {
 description = <<EOT
The type of the Resource Explorer index. FORCE-NEW — changing this destroys and
recreates the index. REQUIRED. Valid values:

 - LOCAL: indexes resources in this Region only.
 - AGGREGATOR: indexes resources across every Region that has a LOCAL index,
 turning this Region into the account's aggregator Region.

Only ONE index (LOCAL or AGGREGATOR) may exist per account per Region, and only
ONE AGGREGATOR index may exist across the entire account, in any Region. Trying
to create a second index in a Region, or a second aggregator anywhere in the
account, fails AWS-side.
EOT
 type = string

 validation {
 condition = contains(["LOCAL", "AGGREGATOR"], var.type)
 error_message = "type must be one of LOCAL or AGGREGATOR."
 }
}

###############################################################################
# Optional views (child collection)
###############################################################################

variable "views" {
 description = <<EOT
Map of optional Resource Explorer views, keyed by a stable name. Each value is
one aws_resourceexplorer2_view scoped to this index's Region. Empty (default)
creates no views — an index alone does not let anyone search until at least one
view exists, so most callers should populate at least one entry.

 - name: view name. Defaults to the map key. Max 64 characters;
 letters, digits, and dash only; must be unique within
 the Region.
 - filters: optional single filter block narrowing which
 resources this view returns. Null (default) returns
 all indexed resource types.
 - filter_string: (Required when filters is set) search-query string,
 e.g. "resourcetype:ec2:instance". See the Resource
 Explorer search query syntax reference.
 - included_properties: optional list of extra fields included in this
 view's search results. Valid values: "tags" (the only
 value AWS currently supports). Empty (default) omits
 them.
 - default_view: whether this view becomes the account's default
 search view for the Region. Defaults to false — secure-by-default posture: promoting a view to default
 silently changes the search scope for every IAM
 principal that searches without explicitly naming a
 view, so this must be a deliberate, explicit opt-in
 per view rather than the out-of-the-box behavior.
 - scope: optional root ARN of the account, an organizational
 unit (OU), or an organization to scope this view to.
 Null (default) scopes the view to the current
 account.
 - tags: per-view tags, merged over (and winning against)
 the module-level tags.
EOT
 type = map(object({
 name = optional(string)
 filters = optional(object({
 filter_string = string
 }))
 included_properties = optional(list(string), [])
 default_view = optional(bool, false)
 scope = optional(string)
 tags = optional(map(string), {})
 }))
 default = {}

 validation {
 condition = alltrue([
 for k, v in var.views: v.name == null || can(regex("^[A-Za-z0-9-]{1,64}$", v.name))
 ])
 error_message = "views[*].name must be 1-64 characters: letters, digits, and dashes only."
 }

 validation {
 condition = alltrue([
 for k, v in var.views: alltrue([
 for p in v.included_properties: p == "tags"
 ])
 ])
 error_message = "views[*].included_properties entries must be \"tags\" — the only value AWS Resource Explorer currently supports."
 }

 validation {
 condition = length([for k, v in var.views: k if v.default_view]) <= 1
 error_message = "At most one entry in views may set default_view = true — only one default view is allowed per Region."
 }
}

###############################################################################
# Universal tail
###############################################################################

variable "tags" {
 description = <<EOT
A map of tags to assign to all taggable resources created by this module (the
index, and any view that does not set its own per-view tags). These merge with
provider-level default_tags; resource tags win on key conflict. The computed
tags_all output reflects the merged set. Per-view tags merge over (and win
against) these module tags.
EOT
 type = map(string)
 default = {}
}

variable "timeouts" {
 description = <<EOT
Optional Terraform operation timeouts for the Resource Explorer index. The view
resource does not support configurable timeouts. Left null, the provider's own
defaults apply (create/update 2h, delete 10m).
EOT
 type = object({
 create = optional(string)
 update = optional(string)
 delete = optional(string)
 })
 default = {}
}
