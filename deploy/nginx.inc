# Inside the existing TLS server for lilicoconut.me only.
location ^~ /murphy/ {
    client_max_body_size 11m;
    proxy_http_version 1.1;
    proxy_buffering off;
    proxy_read_timeout 110s;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header Host $host;
    proxy_pass http://127.0.0.1:18081;
}
