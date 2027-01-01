# FPGA-Based Visual Defect Detection

The FPGA receives a reference image and a test image over UDP, compares them, and sends a binary defect mask back to the PC. Both images are 256 × 256 grayscale by default.

## Image processing

1. **Pixel difference** — Set a mask bit to 1 when the absolute difference between corresponding pixels exceeds the threshold (default 20).
2. **Erosion** — Keep a bit set only if all nine bits in its 3 × 3 neighborhood are 1. This removes isolated spots.
3. **Dilation** — Set a bit if any bit in its 3 × 3 neighborhood is 1. This expands the surviving regions back toward their original size.

## Double buffering

The Ethernet receiver uses two buffers in a ping-pong scheme. While one buffer receives the next packet, the IPv4 module reads the previous packet from the other. The buffers swap roles for successive packets.
