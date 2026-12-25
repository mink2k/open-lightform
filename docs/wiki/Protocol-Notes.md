# Protocol Notes

Observed on an LF1. Unofficial and possibly incomplete.

| Port | Use |
| --- | --- |
| 50051 | gRPC control, `/metarpc.MetaRPC/Talk` |
| 7344 | Live frames over HTTP |
| 7345 | Scan images over HTTP |
| 7346 | Show upload over HTTP |

## Playback messages

Every request is `{1: request id, 2: {command field: payload}}`. The device answers with the same id and the command in field 3.

| Command | Field bytes | Payload |
| --- | --- | --- |
| Play | `d2c7c1d10c` | empty |
| Pause | `f2f7d7c805` | empty |
| Stop | `bae1ba60` | empty |
| Select slide | `92ddd9d307` | field `a0e4d49c08` = index from 0, empty for the first slide |

Implementation: [control.py](https://github.com/mink2k/open-lightform/blob/main/Resources/LF1Tools/control.py).
