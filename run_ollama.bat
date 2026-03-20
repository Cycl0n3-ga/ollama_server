@echo off
:: 設定字元集為 UTF-8，確保終端機解析正常
chcp 65001 >nul
echo ==========================================
echo [1/5] 設定環境變數與動態模型參數
echo ==========================================
set OLLAMA_HOST=127.0.0.1:11478
:: 定義目標上下文長度 (可依 VRAM 容量自由修改)
set TARGET_CONTEXT=131072
:: 動態組合模型名稱，確保快取隔離 (例如：gptoss20b_131072)
set MODEL_NAME=gptoss20b_%TARGET_CONTEXT%
echo ==========================================
echo [2/5] 驗證 11478 埠狀態與啟動ollama
echo ==========================================
:: 透過 netstat 尋找是否有進程正在 LISTENING 11478 埠 (取代不可靠的 tasklist)
netstat -ano | findstr "127.0.0.1:11478" >nul
if %ERRORLEVEL% NEQ 0 (
    echo [INFO] 正在啟動自訂 Ollama 伺服器
    start /b ollama serve
    :: 利用 ICMP 封包延遲 4 秒，等待 Socket 完全綁定
    ping 127.0.0.1 -n 5 > nul
) else (
    echo [INFO] 11478 埠已成功綁定，略過啟動。
)
echo ==========================================
echo [3/5] 驗證與編譯 (%MODEL_NAME%)
echo ==========================================
ollama list | findstr "%MODEL_NAME%" >nul
if %ERRORLEVEL% NEQ 0 (
    echo [INFO] 未偵測到目標模型，開始執行底層編譯...
    echo FROM gpt-oss:20b > Modelfile.tmp
    :: 注入環境變數作為上下文參數
    echo PARAMETER num_ctx %TARGET_CONTEXT% >> Modelfile.tmp
    ollama create %MODEL_NAME% -f Modelfile.tmp
    del Modelfile.tmp
) else (
    echo [INFO] 模型 %MODEL_NAME% 已存在記憶體快取中，跳過編譯。
)
echo ==========================================
echo [4/5] 啟動實時硬體監控 (RTX 5000 Ada)...
echo ==========================================
:: 開啟獨立視窗，每秒更新 VRAM 與 GPU 使用率
start cmd /k "nvidia-smi --query-gpu=utilization.gpu,memory.used,memory.total --format=csv -l 1"
echo ==========================================
echo [5/5] 建立 SSH 隧道 (算力輸出)
echo ==========================================
:: 自動重連
:SSHTunnel
echo [INFO] 正在連線 140.114.78.137
echo [INFO] 提示：輸入密碼後視窗將會停滯
:: -R 127.0.0.1:... 強制遠端僅綁定 localhost
:: 導入 ServerAlive 機制維持心跳，ExitOnForwardFailure 確保綁定失敗時觸發重連
ssh -N -R 127.0.0.1:11478:127.0.0.1:11478 cyclone@140.114.78.137 -o ServerAliveInterval=60 -o ServerAliveCountMax=3 -o ExitOnForwardFailure=yes
echo [WARN] 偵測到 SSH 隧道異常斷線或綁定失敗，3 秒後啟動自動重連機制...
ping 127.0.0.1 -n 4 > nul
goto SSHTunnel
