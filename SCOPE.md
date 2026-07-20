# terraform-aws-resource-explorer — SCOPE

Composite module for a secure-by-default AWS Resource Explorer index plus its
optional search views. It owns a single per-Region index (`LOCAL` or
`AGGREGATOR`) and zero-or-more views scoped to that index, so a single module
call turns a Region on for account (or account+org) resource search without
silently promoting any view to be everyone's default search scope.

- **Module type:** Composite
- **Primary resource (keystone):** `aws_resourceexplorer2_index.this`

## In-scope resources

The module manages **all** of the following (allow-list):

- `aws_resourceexplorer2_index` — keystone (the per-Region index; `type` =
  `LOCAL` or `AGGREGATOR`)
- `aws_resourceexplorer2_view` — optional search views (`for_each` over
  `map(object(...))`), each with an optional `filters` block, optional
  `included_property` blocks, and an optional `scope`

## Out-of-scope resources (consumed by reference)

Nothing is created outside the allow-list above. This module does not create
or manage:

- **IAM principals** that call `resource-explorer-2:*` / `resource-explorer-2:GetView`
  APIs at runtime — referenced by ARN only, never created here
- **AWS Organizations** structure (organization, OU, delegated administrator)
  needed for a `scope` value that targets an OU or organization ARN, or for an
  organization-wide aggregator — consumed by reference (`terraform-aws-organizations`,
  Phase 7); this module does not enable Resource Explorer's organization
  integration
- **The Resource Explorer service-linked role**, `AWSServiceRoleForResourceExplorer`,
  which AWS auto-creates on first index creation in the account — not a
  Terraform-managed resource

## Consumes

| Input | Type | Source module |
|---|---|---|
| `views[*].scope` | `string` (root account/OU/organization ARN) | `terraform-aws-organizations` (Phase 7), when scoping a view beyond the current account |

> **Effectively a foundation/observability module** — Resource Explorer
> consumes no infrastructure identifiers (no `vpc_id`, no `kms_key_arn`); it
> indexes existing account resources by querying the AWS control plane
> directly, not through any Terraform-managed dependency.

## Required IAM permissions

Least-privilege actions the Terraform identity needs:

| Action | Required for |
|---|---|
| `resource-explorer-2:CreateIndex`, `resource-explorer-2:GetIndex`, `resource-explorer-2:UpdateIndexType`, `resource-explorer-2:DeleteIndex` | Index lifecycle |
| `resource-explorer-2:CreateView`, `resource-explorer-2:GetView`, `resource-explorer-2:UpdateView`, `resource-explorer-2:DeleteView`, `resource-explorer-2:ListViews` | View lifecycle |
| `resource-explorer-2:AssociateDefaultView`, `resource-explorer-2:GetDefaultView`, `resource-explorer-2:DisassociateDefaultView` | Setting/clearing `default_view` |
| `resource-explorer-2:TagResource`, `resource-explorer-2:UntagResource`, `resource-explorer-2:ListTagsForResource` | Tagging (index and views) |
| `iam:CreateServiceLinkedRole` (service `resource-explorer-2.amazonaws.com`) | First index creation in the account auto-creates `AWSServiceRoleForResourceExplorer` |

> No `iam:PassRole` is required — Resource Explorer has no execution-role
> concept; it queries the account/Region control plane directly under the
> calling identity's own permissions.

## AWS Prerequisites

- **Per-Region opt-in, per-account singleton shape.** Resource Explorer is off
  by default in every Region. Creating an index turns it on for that Region
  only. **Only one index (LOCAL or AGGREGATOR) may exist per account per
  Region**, and **only one AGGREGATOR index may exist across the entire
  account**, in any Region — attempting a second aggregator anywhere in the
  account fails `CreateIndex`.
- **Aggregator vs local.** An `AGGREGATOR` index in one Region automatically
  discovers and aggregates every `LOCAL` index that exists in the account's
  other Regions at query time; it is not itself a replication target you
  populate — see the *AWS Resource Explorer User Guide* section "Turning on
  cross-Region search using an aggregator index".
- **Service-linked role.** `AWSServiceRoleForResourceExplorer` is created
  automatically on first index creation in the account; the executing role
  needs `iam:CreateServiceLinkedRole` the first time only.
- **Organizations integration is out of scope here.** Multi-account,
  organization-wide Resource Explorer (a delegated administrator account
  indexing every member account) is configured at the Organizations layer
  (`aws_organizations_organization` "management account" opt-in), not by this
  module — this module's `views[*].scope` only accepts an org/OU ARN once that
  integration already exists elsewhere.
- **Region:** no `region` variable — the index and its views are created in
  whatever Region the caller's provider (or provider alias) targets. Resource
  Explorer is **not** a us-east-1 global-service module; each Region needs its
  own index if you want that Region's resources searchable.
- **Quotas** (per the *AWS Resource Explorer User Guide* — none of these are
  commonly adjustable):
  - **1 index per account per Region.**
  - **1 aggregator index per account** (across all Regions).
  - **1,000 views per account per Region.**
  - **Search results capped at 1,000 matches per query** (`aws_resourceexplorer2_search`
    data source, out of scope for this module).

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Index id (its ARN; provider-deprecated in favor of `arn`) | downstream references |
| `arn` | Index ARN (`arn:aws:resource-explorer-2:<region>:<account>:index/<index-id>`) — cross-resource reference type | IAM policies scoping `resource-explorer-2:*` |
| `type` | The index type (`LOCAL` or `AGGREGATOR`) | governance/audit, conditional logic in root modules |
| `views` | Map of `{ id, arn, default_view, tags_all }` keyed by the `views` map key | search tooling, dashboards referencing a specific view ARN |
| `tags_all` | All tags on the index incl. provider `default_tags` | governance/audit |

## Provider gotchas

- **`type` is FORCE-NEW.** Changing `LOCAL` ↔ `AGGREGATOR` destroys and
  recreates the index — and every view depending on it, since views require an
  index to exist.
- **`aws_resourceexplorer2_index.id` is provider-deprecated** in favor of
  `arn` (same value today); `terraform validate` emits a deprecation warning
  for the `id` output. Kept for the house `id`+`arn` standard, but new wiring
  should prefer `arn`.
- **View creation has no attribute-level dependency on the index.** Nothing in
  `aws_resourceexplorer2_view`'s arguments references the index's id or arn,
  so Terraform cannot infer the create-after ordering from the graph alone —
  the module renders an explicit `depends_on = [aws_resourceexplorer2_index.this]`
  on every view (mirroring the AWS provider's own documented example).
- **Only one aggregator index per account, full stop.** This is an
  account-wide constraint, not scoped to this module's state — a second
  `terraform-aws-resource-explorer` call elsewhere in the account (or another
  Terraform root entirely) targeting a different Region with `type = "AGGREGATOR"`
  will fail at apply even though `terraform plan` shows no local conflict.
- **`included_property` only supports `"tags"` today.** The provider schema
  lists no other valid value; the module's validation blocks anything else
  at plan time rather than letting a typo reach `CreateView`.
- **`tags` vs `tags_all`.** `var.tags` flows to the index and to every view
  (merged with each view's own `tags`); `tags_all` is the computed merge of
  resource tags over provider `default_tags` (resource tags win).
  `default_tags` is the **caller's** provider-block concern.

## Secure-by-default decisions

| Posture | Default | Opt-out |
|---|---|---|
| View promoted to account default search scope | `default_view = false` per view | set `default_view = true` on exactly one view, explicitly |
| View resource-type scope | unfiltered (`filters = null`) unless the caller supplies a `filter_string` | supply `views[*].filters.filter_string` to narrow |
| Included extra properties (e.g. tags) in search results | omitted (`included_properties = []`) unless requested | add `"tags"` to `views[*].included_properties` |
| View account/OU/org scope | current account (`scope = null`) | supply an OU/organization ARN via `views[*].scope` |

> Resource Explorer indexes metadata only (ARNs, types, tags) — it does not
> expose NPI/GLBA-regulated data itself, so there is no encryption-at-rest
> variable to expose here (the index has none in the provider schema). The
> secure-by-default posture for this module is entirely about **not silently
> widening who sees what by default** — hence `default_view` defaulting to
> `false`.

## Design decisions

- One composite owns the index plus its optional views so a single call
  yields a searchable Region, rather than requiring a second module/resource
  for views. Views are `for_each` over a keyed map — matching the vpc/security-group
  child-collection pattern used elsewhere in this library — because an account
  commonly wants more than one view (e.g. one unfiltered, one scoped to a
  specific resource type or OU).
- `default_view` is **not** set on every view by default, unlike most AWS
  console quick-starts that promote the first view created. Casey's treats "what
  search results do I get with no view specified" as a security-relevant
  default that must be explicit, not incidental to module call order.
- Organizations-wide aggregation is deliberately **out of scope**: enabling
  Resource Explorer's AWS Organizations integration (delegated administrator,
  automatic member-account indexing) is an Organizations-layer decision
  (`terraform-aws-organizations`, Phase 7), not a per-Region index concern. This
  module only accepts an org/OU ARN as a view `scope` once that integration
  already exists.
