# FPGA-Based Visual Defect Detection

A Nexys A7 FPGA compares two 256 × 256 grayscale images received over UDP and returns a binary mask marking where the test image differs from the reference.

## Image processing

1. **Pixel difference** marks pixels whose absolute intensity difference exceeds 20 by default.
2. **Erosion** removes isolated spots by keeping a pixel marked only if all nine pixels in its 3 × 3 neighborhood are marked.
3. **Dilation** expands the surviving regions by marking a pixel if any pixel in its 3 × 3 neighborhood is marked.

## Ethernet and double buffering

The PC sends 64 UDP packets per image. The Ethernet receiver alternates between two buffers so it can receive one packet while the IPv4 module reads the previous one.

The FPGA sends the mask back in eight 1,024-byte UDP payloads, with one bit per pixel. During hardware testing, registering the RMII transmit data and enable signals on the falling edge of the 50 MHz clock resolved the observed frame corruption.

## Hardware verification

The test image contained a 32 × 32 square on a uniform background. The PC collected all 8,192 mask bytes and compared the result with a Python reference. The FPGA marked exactly 1,024 pixels, and **all 65,536 pixels matched**.
