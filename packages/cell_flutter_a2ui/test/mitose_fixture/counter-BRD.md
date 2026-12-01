# counter — BRD fragment (Mitose presentation fixture)

A fragment of a Mitose BRD, not a full pipeline document. It exists so
the emitter has a deterministic source of names; it is not run through
`HowTo-Mitose.md` in CI.

| Id | Text | Class |
|---|---|---|
| R1 | An increment command is accepted on ingress `commands` | Logic, not emitted |
| R2 | Each accepted `increment` adds 1 to `counter`, starting at 0 | Logic, not emitted |
| R3 | The screen shows `counter` and a button labeled Increment that sends `increment` | Presentation |
