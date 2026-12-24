// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by an MIT-style license that can be found
// in the LICENSE file.

import expect show *
import serial

import ..src.bmx160

/** Simulates the chip. All sensors measure half of their full range. */
class FakeSensor extends serial.Registers implements serial.Device:
  static RESET-VALUES ::= {0x41: 0x03, 0x43: 0x00}
  values/Map := RESET-VALUES.copy

  registers -> serial.Registers: return this
  read amount/int -> ByteArray: throw "UNIMPLEMENTED"
  write bytes/ByteArray -> none: throw "UNIMPLEMENTED"

  read-bytes register/int count/int -> ByteArray:
    expect-equals 0x04 register
    return ByteArray count: it % 2 == 0 ? 0x00 : 0x40

  write-bytes register/int data/ByteArray -> none:
    data.size.repeat: values[register + it] = data[it]
    if register == 0x7e and data[0] == 0xb6: values = RESET-VALUES.copy

  /** The gyroscope range in degrees per second. */
  gyro-range -> int:
    return {0: 2000, 1: 1000, 2: 500, 3: 250, 4: 125}[values[0x43]]

  /** The accelerometer range in g. */
  accel-range -> int:
    return {0b0011: 2, 0b0101: 4, 0b1000: 8, 0b1100: 16}[values[0x41]]

check sensor/FakeSensor driver/BMX160 --gyro/int --accel/int -> none:
  expect-equals gyro sensor.gyro-range
  expect-equals accel sensor.accel-range
  data := driver.get_all_data
  expect (data.gx * 2 - gyro).abs < gyro * 0.01
      --message="expected $(gyro / 2), got $data.gx"
  expect (data.ax * 2 / 9.8 - accel).abs < accel * 0.01
      --message="expected $(accel / 2)g, got $(data.ax / 9.8)g"

main:
  sensor := FakeSensor
  driver := BMX160 sensor
  check sensor driver --gyro=250 --accel=2

  driver.set_gyro_range GyroRange.GR_125DPS
  check sensor driver --gyro=125 --accel=2
  driver.set_gyro_range GyroRange.GR_500DPS
  check sensor driver --gyro=500 --accel=2
  driver.set_gyro_range GyroRange.GR_1000DPS
  check sensor driver --gyro=1000 --accel=2
  driver.set_gyro_range GyroRange.GR_2000DPS
  check sensor driver --gyro=2000 --accel=2

  driver.set_accel_range AccelRange.MG_LSB_4G
  check sensor driver --gyro=2000 --accel=4
  driver.set_accel_range AccelRange.MG_LSB_8G
  check sensor driver --gyro=2000 --accel=8
  driver.set_accel_range AccelRange.MG_LSB_16G
  check sensor driver --gyro=2000 --accel=16

  // A reset doesn't change the ranges.
  driver.wake_up
  check sensor driver --gyro=2000 --accel=16
