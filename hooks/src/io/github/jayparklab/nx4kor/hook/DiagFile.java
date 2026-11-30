package io.github.jayparklab.nx4kor.hook;

import java.io.FileInputStream;
import java.security.MessageDigest;

/** File metadata for KitKat toolbox builds without stat or sha256sum. */
public final class DiagFile {
    public static void main(String[] args) throws Exception {
        if ("links".equals(args[0])) {
            Object os = Class.forName("libcore.io.Libcore").getField("os").get(null);
            Object stat = Class.forName("libcore.io.Os").getMethod("lstat", String.class).invoke(os, args[1]);
            System.out.println(stat.getClass().getField("st_nlink").get(stat));
            return;
        }
        if (!"sha256".equals(args[0])) throw new IllegalArgumentException(args[0]);
        MessageDigest sha = MessageDigest.getInstance("SHA-256");
        try (FileInputStream file = new FileInputStream(args[1])) {
            byte[] buffer = new byte[8192];
            int count;
            while ((count = file.read(buffer)) != -1) sha.update(buffer, 0, count);
        }
        StringBuilder result = new StringBuilder(64);
        for (byte b : sha.digest()) {
            result.append(Character.forDigit((b & 255) >>> 4, 16));
            result.append(Character.forDigit(b & 15, 16));
        }
        System.out.println(result);
    }
}
