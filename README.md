# NanEyeM to MIPI CSI-2 bridge

Target device: Lattice CrossLink-NX `LIFCL-40-9BG400C`

This project contains synthesizable RTL for a NanEyeM RAW10 camera bridge:

```text
NanEyeM LVDS frontend -> Manchester/word decoder -> frame parser
                    -> CSI-2 RAW10 packetizer -> Lattice hard D-PHY TX IP
```

The NanEyeM electrical interface needs an external high-speed comparator or
LVDS frontend as recommended by the camera datasheet. The RTL input
`naneyem_rx_i` is the resulting digital signal sampled by the FPGA.

## Output format

- MIPI CSI-2
- 1 data lane
- Virtual channel 0
- Data type RAW10 (`0x2b`)
- Active image: 320 x 320
- RAW10 line payload: 400 bytes

## Files

- `rtl/naneyem_csi2_top.sv`: top level.
- `rtl/naneyem_manchester_rx.sv`: oversampling Manchester decoder.
- `rtl/naneyem_frame_parser.sv`: NanEyeM word stream to pixel/frame events.
- `rtl/csi2_raw10_packetizer.sv`: CSI-2 short/long packet byte generator.
- `rtl/csi2_ecc.sv`: CSI-2 header ECC.
- `rtl/csi2_crc16.sv`: CSI-2 payload CRC16.
- `rtl/cdc_async_fifo.sv`: byte-stream CDC into the D-PHY byte clock domain.
- `rtl/lattice_csi2_dphy_tx_stub.sv`: replace with/generated around the
  Lattice hard D-PHY CSI-2 TX IP.
- `constraints/naneyem_csi2_bridge.pdc`: pin/timing template.
- `scripts/create_project.tcl`: Radiant project creation script.

## Radiant flow

1. Open Lattice Radiant for CrossLink-NX.
2. Run `scripts/create_project.tcl` from the Tcl console, or use it as a
   reference to create the project manually.
3. Generate the Lattice MIPI D-PHY/CSI-2 TX IP with the wrapper module name
   `lattice_csi2_dphy_tx`.
4. Replace the placeholder pin names in `constraints/naneyem_csi2_bridge.pdc`.
5. Synthesize, map, place, route, and run static timing.

The included `lattice_csi2_dphy_tx_stub.sv` lets the RTL hierarchy elaborate,
but a real bitstream needs the Lattice hard D-PHY IP connected to the package
pins selected for CSI-2.

## Clocking assumptions

The default parameters assume:

- `clk_sample_i`: 756 MHz sampling clock for 12x oversampling of 63 Mbit/s.
- `clk_tx_i`: CSI-2 packetizer byte clock.

Use Radiant PLLs to derive these clocks and constrain them in the PDC.

## Camera protocol assumptions

The frame parser uses the NanEyeM datasheet structure:

- 12-bit encoded words: start bit, 10-bit pixel/control payload, stop bit.
- 8 non-pixel words before each active row.
- 320 active pixels per row.
- 320 active rows per frame.
- 8 EOF words after the last row.

If your selected NanEyeM register configuration changes line prefix, EOF, or
bit polarity, adjust the parameters in `naneyem_csi2_top.sv`.
