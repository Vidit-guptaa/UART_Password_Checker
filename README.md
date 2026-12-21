# UART Password Checker

A learning project that connects a password verification FSM to a buffered Verilog UART. The host sends ASCII commands over an 8-E-1 serial link and receives a one-byte response.

## Architecture

```text
Host UART TX -> UART RX -> RX FIFO -> byte adapter -> password controller
                                                            |
Host UART RX <- UART TX <- TX FIFO <------ response ---------+
```

| Module | Role |
| --- | --- |
| `UART_access_system` | Connects the UART and application |
| `password_controller` | Decodes commands, compares digits and tracks access |
| `UART_rx_Byte_adapter` | Holds a registered FIFO read until the controller accepts it |
| `UART_SYSTEM` | Provides buffered TX and RX paths |
| `UART_TX_FIFO`, `UART_RX_FIFO` | Manage UART buffering and receive errors |
| `UART_tx`, `UART_rx`, `Sync_FIFO` | Serial cores and synchronous storage |

## Command protocol

The fixed example password is `1234`. Each character is sent as an ASCII byte.

| Input | Response | Effect |
| --- | --- | --- |
| `L1234` | `G` | Unlock |
| `L1235` | `D` | Deny and lock |
| `S` | `U` or `K` | Report unlocked or locked |
| `O` | `O` | Log out |
| Any other command | `E` | Reject the command |

The controller compares one digit at a time and remembers any mismatch. Its response remains valid until the TX FIFO accepts it. Reset clears the access state and cancels a partial login.

## Verification

The integration simulation exercised successful and failed login, status, logout, invalid commands, reset during a partial password and login after reset. The controller bench also checks early mismatches and response backpressure. The adapter bench checks holding a byte while the controller is unready.

The integration bench models the host with UART TX and RX cores. Both sides use the same clock and baud settings. Default system settings are 50 MHz, 9600 baud and 16x RX sampling.

## Waveforms

Open the generated VCD in GTKWave and inspect `host_tx`, `system_tx`, `dut.byte_data`, `dut.controller.state`, `dut.controller.mismatch`, `unlocked` and `host_rx_valid`. The integration bench in this copy records selected signals to keep the file smaller.

The `waves/` directory contains example controller and adapter traces. Generate the integration trace with the command above.

## Limitations

This is an educational design with a hardcoded password and plaintext UART traffic. It provides no cryptographic authentication or attempt limit. An incomplete login waits for more bytes until reset. UART receive errors are one-clock pulses. FPGA synthesis, timing closure and board testing remain future work.
