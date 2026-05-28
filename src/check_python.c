#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main() {
    // Bước 1: Kiểm tra python3.9 có trong PATH không
    int check_exist = system("which python3.9 > /dev/null 2>&1");
    if (check_exist != 0) {
        fprintf(stderr, "Error: Python 3.9 not found\n");
        return 1;
    }

    // Bước 2: Lấy chuỗi version
    FILE *fp = popen("python3.9 --version 2>&1", "r");
    if (fp == NULL) {
        fprintf(stderr, "Error: Failed to run python3.9 --version\n");
        return 1;
    }

    char version_output[128];
    if (fgets(version_output, sizeof(version_output), fp) == NULL) {
        fprintf(stderr, "Error: Failed to read python version output\n");
        pclose(fp);
        return 1;
    }
    pclose(fp);

    // Cắt ký tự newline \n ở cuối
    version_output[strcspn(version_output, "\n")] = 0;

    // Bước 3: In ra terminal
    printf("Detected Python Version: %s\n", version_output);

    // Bước 4: Ghi log vào /tmp/python_ver.log
    FILE *log_file = fopen("/tmp/python_ver.log", "w");
    if (log_file != NULL) {
        fprintf(log_file, "%s\n", version_output);
        fclose(log_file);
    } else {
        fprintf(stderr, "Warning: Could not write to /tmp/python_ver.log\n");
    }

    return 0;
}