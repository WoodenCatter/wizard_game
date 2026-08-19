package org.godotengine.plugin.naoyunbci;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.UsedByGodot;

/**
 * Java entry point for Godot's reflection-based Android plugin registry.
 *
 * The BLE implementation remains in Kotlin. Keeping the exported wrapper in
 * Java makes the methods unambiguous to Godot 4.7's getDeclaredMethods() scan.
 */
public final class NaoyunBciPlugin extends NaoyunBciPluginBase {
    public NaoyunBciPlugin(Godot godot) {
        super(godot);
    }

    @UsedByGodot
    @Override
    public boolean hasBlePermissions() {
        return super.hasBlePermissions();
    }

    @UsedByGodot
    @Override
    public void requestBlePermissions() {
        super.requestBlePermissions();
    }

    @UsedByGodot
    @Override
    public void startScan() {
        super.startScan();
    }

    @UsedByGodot
    @Override
    public void stopScan() {
        super.stopScan();
    }

    @UsedByGodot
    @Override
    public void connectDevice(String address) {
        super.connectDevice(address);
    }

    @UsedByGodot
    @Override
    public void disconnectDevice() {
        super.disconnectDevice();
    }

    @UsedByGodot
    @Override
    public void openBluetoothSettings() {
        super.openBluetoothSettings();
    }

    @UsedByGodot
    @Override
    public String getState() {
        return super.getState();
    }

    @UsedByGodot
    @Override
    public String getDeviceInfo() {
        return super.getDeviceInfo();
    }

    @UsedByGodot
    @Override
    public String getScanResultsJson() {
        return super.getScanResultsJson();
    }

    @UsedByGodot
    @Override
    public String getDiagnosticsJson() {
        return super.getDiagnosticsJson();
    }

    @UsedByGodot
    @Override
    public boolean isCommandPipelineReady() {
        return super.isCommandPipelineReady();
    }

    @UsedByGodot
    @Override
    public void setCommandDeliveryEnabled(boolean enabled) {
        super.setCommandDeliveryEnabled(enabled);
    }
}
