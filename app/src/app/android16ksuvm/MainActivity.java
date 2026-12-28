package app.android16ksuvm;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;

/**
 * Skeleton launcher for the QEMU full-system Android 16 + KernelSU VM.
 * The kernel Image (GKI android16-6.12 + built-in KernelSU) and
 * qemu-system-aarch64 are NOT bundled in this skeleton APK: import the
 * kernel from the Release, drop a QEMU arm64 build into the app files dir,
 * then Start execs it with -machine virt. Host-side run-qemu.sh is the
 * verified path; this activity is the on-phone shell for the same command.
 */
public class MainActivity extends Activity {
    private TextView log;
    private static final int PICK_KERNEL = 1;

    private File kernelFile() { return new File(getFilesDir(), "Image"); }
    private File qemuFile() {
        File n = new File(getApplicationInfo().nativeLibraryDir, "libqemu-system-aarch64.so");
        return n.exists() ? n : new File(getFilesDir(), "qemu-system-aarch64");
    }

    private void say(String s) { log.append(s + "\n"); }

    private void status() {
        log.setText("");
        say("Android16 KSU VM (skeleton)");
        say("真 KernelSU 在内核里: GKI android16-6.12 + CONFIG_KSU=y");
        say("kernel: " + kernelFile() + " exists=" + kernelFile().exists()
                + (kernelFile().exists() ? " size=" + kernelFile().length() : ""));
        say("qemu:   " + qemuFile() + " exists=" + qemuFile().exists());
        say("cmd: qemu-system-aarch64 -machine virt -cpu cortex-a72 -m 4096 -smp 4"
                + " -kernel Image -append console=ttyAMA0");
        say("没真机实测: 手机上 TCG 全系统模拟很慢, 先用电脑 run-qemu.sh 验证。");
    }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        log = new TextView(this);
        log.setTextSize(13);
        ScrollView sv = new ScrollView(this);
        sv.addView(log);
        Button pick = new Button(this);
        pick.setText("导入内核 Image");
        pick.setOnClickListener(v -> {
            Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT);
            i.setType("*/*");
            startActivityForResult(i, PICK_KERNEL);
        });
        Button start = new Button(this);
        start.setText("启动 VM");
        start.setOnClickListener(v -> startVm());
        Button refresh = new Button(this);
        refresh.setText("刷新状态");
        refresh.setOnClickListener(v -> status());
        root.addView(pick); root.addView(start); root.addView(refresh);
        root.addView(sv);
        setContentView(root);
        status();
    }

    private void startVm() {
        if (!kernelFile().exists()) { toast("先导入内核 Image"); return; }
        if (!qemuFile().exists()) { toast("缺 qemu-system-aarch64, 见 README"); return; }
        try {
            qemuFile().setExecutable(true);
            Process p = new ProcessBuilder(qemuFile().getAbsolutePath(),
                    "-machine", "virt", "-cpu", "cortex-a72",
                    "-m", "4096", "-smp", "4",
                    "-kernel", kernelFile().getAbsolutePath(),
                    "-nographic",
                    "-append", "console=ttyAMA0 androidboot.selinux=permissive")
                    .redirectErrorStream(true)
                    .directory(getFilesDir())
                    .start();
            say("QEMU started pid, reading serial log...");
            new Thread(() -> {
                try (InputStream in = p.getInputStream()) {
                    byte[] buf = new byte[4096]; int n;
                    while ((n = in.read(buf)) > 0) {
                        String s = new String(buf, 0, n);
                        runOnUiThread(() -> log.append(s));
                    }
                } catch (Exception e) {
                    runOnUiThread(() -> say("qemu log error: " + e));
                }
            }).start();
        } catch (Exception e) {
            say("start failed: " + e);
        }
    }

    @Override protected void onActivityResult(int req, int res, Intent data) {
        super.onActivityResult(req, res, data);
        if (req != PICK_KERNEL || res != RESULT_OK || data == null) return;
        Uri uri = data.getData();
        new Thread(() -> {
            try (InputStream in = getContentResolver().openInputStream(uri);
                 FileOutputStream out = new FileOutputStream(kernelFile())) {
                byte[] buf = new byte[65536]; int n;
                while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
                runOnUiThread(this::status);
            } catch (Exception e) {
                runOnUiThread(() -> say("import failed: " + e));
            }
        }).start();
    }

    private void toast(String s) { Toast.makeText(this, s, Toast.LENGTH_SHORT).show(); }
}
