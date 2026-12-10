This chart was copied from `opp-policy-chart` 0.1.2 at
`https://charts.validatedpatterns.io/` for the ROSA HCP test.

The local change renders `SubmarinerConfig.spec.NATTEnable` for the VXLAN cable
driver. The upstream template emitted it only for libreswan, so the HCP values
override could not disable NAT traversal for gateways connected by VPC peering.
