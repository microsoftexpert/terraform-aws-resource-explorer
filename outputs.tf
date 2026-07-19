###############################################################################
# Primary outputs (id + arn)
###############################################################################

output "id" {
 description = <<EOT
The id of the Resource Explorer index (its ARN — Resource Explorer uses the ARN
as the resource id). NOTE: the provider marks aws_resourceexplorer2_index.id as
deprecated in favor of arn (same value today); prefer the arn output for new
wiring.
EOT
 value = aws_resourceexplorer2_index.this.id
}

output "arn" {
 description = <<EOT
The ARN of the Resource Explorer index
(arn:aws:resource-explorer-2:<region>:<account-id>:index/<index-id>) —
cross-resource reference type consumed by IAM policies scoping
resource-explorer-2 actions and by the AWS Console/CLI aggregator wiring.
EOT
 value = aws_resourceexplorer2_index.this.arn
}

output "type" {
 description = "The type of the index (LOCAL or AGGREGATOR)."
 value = aws_resourceexplorer2_index.this.type
}

###############################################################################
# Views
###############################################################################

output "views" {
 description = <<EOT
Map of created views keyed by the views map key. Each value exposes the view's
id, arn, default_view flag, and tags_all.
EOT
 value = {
 for k, v in aws_resourceexplorer2_view.this: k => {
 id = v.id
 arn = v.arn
 default_view = v.default_view
 tags_all = v.tags_all
 }
 }
}

###############################################################################
# Tags
###############################################################################

output "tags_all" {
 description = "All tags on the index, including those inherited from provider default_tags (resource tags win on key conflict)."
 value = aws_resourceexplorer2_index.this.tags_all
}
