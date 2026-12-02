# GuardDuty Alerts

[AWS GuardDuty](https://aws.amazon.com/guardduty/) is part of the AWS security
suite, configured to look for potential security issues from a variety
of sources - Network requests, command execution, EKS events, CloudTrail logs, etc.

## What it may be useful for?

It may be useful as both a generic security scanning tool that tell us about
active exploits happening in our cluster, as well as an addition to `cryptnono`
to help catch for cryptomining attacks.

## How does this work?

GuardDuty reports "findings" (see [full list](https://docs.aws.amazon.com/guardduty/latest/ug/guardduty_finding-types-active.html))
when it detects some kind of threat, and reports it. You can look at the
reports either through the AWS Console, or through the `#alerts-guardduty-findings` slack channel on the 2i2c slack.

We currently have the following data sources enabled:

1. Network & DNS Logs (can not be disabled)
2. EKS Audit Logs Monitoring

These should help with our primary aim - [detecting crypto mining](https://aws.amazon.com/blogs/security/detecting-and-preventing-crypto-mining-in-your-aws-environment/) without being *too* expensive. EKS Runtime Monitoring would add another layer of protection, but can get expensive - it's `$1.5` per vCPU per month, and that is *expensive*.

## How to respond to an alert?

When there's a GuardDuty alert on the slack channel, you should be able to
click through to the page on PagerDuty to see more details about the alert
itself. Ideally, we would be able to use the information to decide if
it is a real issue, or if it's a false positive. If it's a real issue,
particularly around cryptomining, see if it is possible to fix it by
changing cryptnono config. If not, we can avoid false positives by creating
[suppression rules](https://docs.aws.amazon.com/guardduty/latest/ug/findings_suppression-rule.html).

## Comparison to `cryptnono`

We are experimenting with it as a potential way to add another layer of
cryptomining protection, on top of `cryptnono`. Cryptnono is still better,
because:

1. It automatically kills the processes, rather than making an alert for
   us to go check
2. It doesn't cost us extra - GuardDuty can get expensive.
3. We have more control over what it does and doesn't, unlike with GuardDuty

So GuardDuty should be treated as an additional layer of protection on top of
cryptnono, rather than a replacement.