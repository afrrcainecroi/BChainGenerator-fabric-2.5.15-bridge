#!/usr/bin/guile -s
!#

(use-modules (ice-9 format)
             (ice-9 ports)
             (srfi srfi-1)
             (json))

;; =============================================================================
;; Variabili Globali
;; =============================================================================
(define *domain* "")
(define *num-orgs* 0)
(define *num-peers* 0)
(define *num-orderers* 0)
(define *channel-id* "")
(define *network-name* "")
(define *fabver* "")



(define (load-config)
  (let ((config-file "generatore.json"))
    (display (format #f "Lettura configurazione da ~a...\n" config-file))
    (let ((config (call-with-input-file config-file json->scm)))
      (set! *domain* (assoc-ref config "base-domain"))
      (set! *num-orgs* (assoc-ref config "num-of-orgs"))
      (set! *num-peers* (assoc-ref config "num-of-peers-per-org"))
      (set! *num-orderers* (assoc-ref config "num-of-orderers"))
      (set! *channel-id* (assoc-ref config "channelid"))
      (set! *network-name* (assoc-ref config "network-name"))
      (set! *fabver* (assoc-ref config "fabver")))))

(define (sh cmd) (system cmd))

(define (generate-node-ou-config target-dir ca-cert)
  (let ((filepath (format #f "~a/config.yaml" target-dir)))
    (call-with-output-file filepath
      (lambda (port)
        (display "NodeOUs:\n  Enable: true\n" port)
        (format port "  ClientOUIdentifier:\n    Certificate: cacerts/~a\n    OrganizationalUnitIdentifier: client\n" ca-cert)
        (format port "  PeerOUIdentifier:\n    Certificate: cacerts/~a\n    OrganizationalUnitIdentifier: peer\n" ca-cert)
        (format port "  AdminOUIdentifier:\n    Certificate: cacerts/~a\n    OrganizationalUnitIdentifier: admin\n" ca-cert)
        (format port "  OrdererOUIdentifier:\n    Certificate: cacerts/~a\n    OrganizationalUnitIdentifier: orderer\n" ca-cert)))))

(define (generate-orderers)
  (let* ((ord-org-dir (format #f "crypto-config/ordererOrganizations/~a" *domain*))
         (ca-dir      (format #f "~a/ca" ord-org-dir))
         (msp-dir     (format #f "~a/msp" ord-org-dir))
         (ca-cert     (format #f "ca.~a-cert.pem" *domain*))
         (ca-key      (format #f "ca.~a-key.pem" *domain*)))
    (display "\n---> Generazione Root CA per OrdererOrg...\n")
    (sh (format #f "mkdir -p ~a ~a/cacerts ~a/tlscacerts" ca-dir msp-dir msp-dir))
    (sh (format #f "openssl ecparam -name prime256v1 -genkey -noout -out ~a/~a" ca-dir ca-key))
    (sh (format #f "openssl req -new -x509 -key ~a/~a -out ~a/~a -days 3650 -subj \"/C=IT/ST=Lazio/L=Rome/O=Orderer/CN=ca.~a\"" ca-dir ca-key ca-dir ca-cert *domain*))
    (sh (format #f "cp ~a/~a ~a/cacerts/" ca-dir ca-cert msp-dir))
    (sh (format #f "cp ~a/~a ~a/tlscacerts/" ca-dir ca-cert msp-dir))
    (generate-node-ou-config msp-dir ca-cert)

    (for-each 
     (lambda (i)
       (let* ((ord-name (if (= i 1) "orderer" (format #f "orderer~a" i)))
              (ord-dir  (format #f "~a/orderers/~a.~a" ord-org-dir ord-name *domain*)))
         (format #t "  -> Generazione certificati per ~a...\n" ord-name)
         (sh (format #f "mkdir -p ~a/msp/keystore ~a/msp/signcerts ~a/msp/cacerts ~a/msp/tlscacerts ~a/tls" ord-dir ord-dir ord-dir ord-dir ord-dir))
         (sh (format #f "cp ~a/~a ~a/msp/cacerts/" ca-dir ca-cert ord-dir))
         (sh (format #f "cp ~a/~a ~a/msp/tlscacerts/" ca-dir ca-cert ord-dir))
         (sh (format #f "cp ~a/~a ~a/tls/ca.crt" ca-dir ca-cert ord-dir))
         (generate-node-ou-config (format #f "~a/msp" ord-dir) ca-cert)
         (sh (format #f "openssl ecparam -name prime256v1 -genkey -noout -out ~a/msp/keystore/server.key" ord-dir))
         (sh (format #f "openssl req -new -key ~a/msp/keystore/server.key -out ~a/server.csr -subj \"/C=IT/ST=Lazio/L=Rome/O=Orderer/OU=orderer/CN=~a.~a\"" ord-dir ord-dir ord-name *domain*))
         (sh (format #f "echo \"subjectAltName=DNS:~a.~a,DNS:localhost,IP:127.0.0.1\" > ~a/extfile.cnf" ord-name *domain* ord-dir))
         (sh (format #f "openssl x509 -req -in ~a/server.csr -CA ~a/~a -CAkey ~a/~a -CAcreateserial -out ~a/msp/signcerts/server.crt -days 1000 -extfile ~a/extfile.cnf" ord-dir ca-dir ca-cert ca-dir ca-key ord-dir ord-dir))
         (sh (format #f "cp ~a/msp/signcerts/server.crt ~a/tls/server.crt" ord-dir ord-dir))
         (sh (format #f "cp ~a/msp/keystore/server.key ~a/tls/server.key" ord-dir ord-dir))
         (sh (format #f "rm -f ~a/server.csr ~a/extfile.cnf" ord-dir ord-dir))))
     (iota *num-orderers* 1))
    (sh (format #f "rm -f ~a/*.srl" ca-dir))))

(define (generate-peers)
  (for-each
   (lambda (org-num)
     (let* ((org-name   (format #f "org~a" org-num))
            (org-domain (format #f "~a.~a" org-name *domain*))
            (org-dir    (format #f "crypto-config/peerOrganizations/~a" org-domain))
            (ca-dir     (format #f "~a/ca" org-dir))
            (msp-dir    (format #f "~a/msp" org-dir))
            (ca-cert    (format #f "ca.~a-cert.pem" org-domain))
            (ca-key     (format #f "ca.~a-key.pem" org-domain)))
       (format #t "\n---> Generazione Root CA per ~a...\n" org-name)
       (sh (format #f "mkdir -p ~a ~a/cacerts ~a/tlscacerts" ca-dir msp-dir msp-dir))
       (sh (format #f "openssl ecparam -name prime256v1 -genkey -noout -out ~a/~a" ca-dir ca-key))
       (sh (format #f "openssl req -new -x509 -key ~a/~a -out ~a/~a -days 3650 -subj \"/C=IT/ST=Lazio/L=Rome/O=Org~a/CN=ca.~a\"" ca-dir ca-key ca-dir ca-cert org-num org-domain))
       (sh (format #f "cp ~a/~a ~a/cacerts/" ca-dir ca-cert msp-dir))
       (sh (format #f "cp ~a/~a ~a/tlscacerts/" ca-dir ca-cert msp-dir))
       (generate-node-ou-config msp-dir ca-cert)

       (for-each
        (lambda (p)
          (let* ((peer-name (format #f "peer~a" p))
                 (peer-dir  (format #f "~a/peers/~a.~a" org-dir peer-name org-domain)))
            (format #t "  -> Generazione certificati per ~a.~a...\n" peer-name org-domain)
            (sh (format #f "mkdir -p ~a/msp/keystore ~a/msp/signcerts ~a/msp/cacerts ~a/msp/tlscacerts ~a/tls" peer-dir peer-dir peer-dir peer-dir peer-dir))
            (sh (format #f "cp ~a/~a ~a/msp/cacerts/" ca-dir ca-cert peer-dir))
            (sh (format #f "cp ~a/~a ~a/msp/tlscacerts/" ca-dir ca-cert peer-dir))
            (sh (format #f "cp ~a/~a ~a/tls/ca.crt" ca-dir ca-cert peer-dir))
            (generate-node-ou-config (format #f "~a/msp" peer-dir) ca-cert)
            (sh (format #f "openssl ecparam -name prime256v1 -genkey -noout -out ~a/msp/keystore/server.key" peer-dir))
            (sh (format #f "openssl req -new -key ~a/msp/keystore/server.key -out ~a/server.csr -subj \"/C=IT/ST=Lazio/L=Rome/O=Org~a/OU=peer/CN=~a.~a\"" peer-dir peer-dir org-num peer-name org-domain))
            (sh (format #f "echo \"subjectAltName=DNS:~a.~a,DNS:localhost,IP:127.0.0.1\" > ~a/extfile.cnf" peer-name org-domain peer-dir))
            (sh (format #f "openssl x509 -req -in ~a/server.csr -CA ~a/~a -CAkey ~a/~a -CAcreateserial -out ~a/msp/signcerts/server.crt -days 1000 -extfile ~a/extfile.cnf" peer-dir ca-dir ca-cert ca-dir ca-key peer-dir peer-dir))
            (sh (format #f "cp ~a/msp/signcerts/server.crt ~a/tls/server.crt" peer-dir peer-dir))
            (sh (format #f "cp ~a/msp/keystore/server.key ~a/tls/server.key" peer-dir peer-dir))
            (sh (format #f "rm -f ~a/server.csr ~a/extfile.cnf" peer-dir peer-dir))))
        (iota *num-peers* 0))

       (let ((admin-dir (format #f "~a/users/Admin@~a" org-dir org-domain)))
         (format #t "  -> Generazione certificati Admin per ~a...\n" org-name)
         (sh (format #f "mkdir -p ~a/msp/keystore ~a/msp/signcerts ~a/msp/cacerts ~a/msp/tlscacerts" admin-dir admin-dir admin-dir admin-dir))
         (sh (format #f "cp ~a/~a ~a/msp/cacerts/" ca-dir ca-cert admin-dir))
         (sh (format #f "cp ~a/~a ~a/msp/tlscacerts/" ca-dir ca-cert admin-dir))
         (generate-node-ou-config (format #f "~a/msp" admin-dir) ca-cert)
         (sh (format #f "openssl ecparam -name prime256v1 -genkey -noout -out ~a/msp/keystore/client.key" admin-dir))
         (sh (format #f "openssl req -new -key ~a/msp/keystore/client.key -out ~a/client.csr -subj \"/C=IT/ST=Lazio/L=Rome/O=Org~a/OU=admin/CN=Admin@~a\"" admin-dir admin-dir org-num org-domain))
         (sh (format #f "openssl x509 -req -in ~a/client.csr -CA ~a/~a -CAkey ~a/~a -CAcreateserial -out ~a/msp/signcerts/client.crt -days 1000" admin-dir ca-dir ca-cert ca-dir ca-key admin-dir))
         (sh (format #f "rm -f ~a/client.csr ~a/*.srl" admin-dir ca-dir)))))
   (iota *num-orgs* 1)))

(define (generate-configtx)
  (display "\n---> Generazione dinamica di configtx.yaml...\n")
  (call-with-output-file "configtx.yaml"
    (lambda (port)
      (display "Organizations:\n" port)
      (display "    - &OrdererOrg\n        Name: OrdererOrg\n        ID: OrdererMSP\n" port)
      (format port "        MSPDir: crypto-config/ordererOrganizations/~a/msp\n" *domain*)
      (display "        Policies:\n            Readers: {Type: Signature, Rule: \"OR('OrdererMSP.member')\"}\n            Writers: {Type: Signature, Rule: \"OR('OrdererMSP.member')\"}\n            Admins: {Type: Signature, Rule: \"OR('OrdererMSP.admin')\"}\n\n" port)

      (for-each
       (lambda (org-num)
         (let ((org-name (format #f "Org~aMSP" org-num))
               (domain   (format #f "org~a.~a" org-num *domain*)))
           (format port "    - &Org~a\n        Name: ~a\n        ID: ~a\n" org-num org-name org-name)
           (format port "        MSPDir: crypto-config/peerOrganizations/~a/msp\n" domain)
           (display "        Policies:\n" port)
           (format port "            Readers: {Type: Signature, Rule: \"OR('~a.admin', '~a.peer', '~a.client')\"}\n" org-name org-name org-name)
           (format port "            Writers: {Type: Signature, Rule: \"OR('~a.admin', '~a.client')\"}\n" org-name org-name)
           (format port "            Admins: {Type: Signature, Rule: \"OR('~a.admin')\"}\n" org-name)
           (format port "            Endorsement: {Type: Signature, Rule: \"OR('~a.peer')\"}\n" org-name)
           (display "        AnchorPeers:\n" port)
           (format port "            - Host: peer0.~a\n" domain)
           (format port "              Port: ~a\n\n" (+ 7050 (* (- org-num 1) 100) 1))))
       (iota *num-orgs* 1))

      (display "Capabilities:\n    Channel: &ChannelCapabilities\n        V2_0: true\n    Orderer: &OrdererCapabilities\n        V2_0: true\n    Application: &ApplicationCapabilities\n        V2_0: true\n\n" port)
      (display "Application: &ApplicationDefaults\n    Organizations:\n    Policies:\n        Readers: {Type: ImplicitMeta, Rule: \"ANY Readers\"}\n        Writers: {Type: ImplicitMeta, Rule: \"ANY Writers\"}\n        Admins: {Type: ImplicitMeta, Rule: \"MAJORITY Admins\"}\n        LifecycleEndorsement: {Type: ImplicitMeta, Rule: \"MAJORITY Endorsement\"}\n        Endorsement: {Type: ImplicitMeta, Rule: \"MAJORITY Endorsement\"}\n    Capabilities:\n        <<: *ApplicationCapabilities\n\n" port)
      (display "Channel: &ChannelDefaults\n    Policies:\n        Readers: {Type: ImplicitMeta, Rule: \"ANY Readers\"}\n        Writers: {Type: ImplicitMeta, Rule: \"ANY Writers\"}\n        Admins: {Type: ImplicitMeta, Rule: \"MAJORITY Admins\"}\n    Capabilities:\n        <<: *ChannelCapabilities\n\n" port)
      
      (display "Orderer: &OrdererDefaults\n    OrdererType: etcdraft\n    Addresses:\n" port)
      (for-each (lambda (i) (format port "        - orderer~a.~a:~a\n" (if (= i 1) "" i) *domain* (+ 7050 (* (- i 1) 100)))) (iota *num-orderers* 1))
      (display "    BatchTimeout: 1ms\n    BatchSize:\n        MaxMessageCount: 2\n        AbsoluteMaxBytes: 99 MB\n        PreferredMaxBytes: 4 MB\n    Organizations:\n    Policies:\n        Readers: {Type: ImplicitMeta, Rule: \"ANY Readers\"}\n        Writers: {Type: ImplicitMeta, Rule: \"ANY Writers\"}\n        Admins: {Type: ImplicitMeta, Rule: \"MAJORITY Admins\"}\n        BlockValidation: {Type: ImplicitMeta, Rule: \"ANY Writers\"}\n\n" port)

      (display "Profiles:\n    TwoOrgsChannel:\n        <<: *ChannelDefaults\n        Orderer:\n            <<: *OrdererDefaults\n            Organizations:\n                - *OrdererOrg\n            Capabilities:\n                <<: *OrdererCapabilities\n            EtcdRaft:\n                Consenters:\n" port)
      
      (for-each
       (lambda (i)
         (let* ((ord-name (if (= i 1) "orderer" (format #f "orderer~a" i)))
                (ord-host (format #f "~a.~a" ord-name *domain*))
                (ord-port (+ 7050 (* (- i 1) 100))))
           (format port "                - Host: ~a\n                  Port: ~a\n" ord-host ord-port)
           (format port "                  ClientTLSCert: crypto-config/ordererOrganizations/~a/orderers/~a/tls/server.crt\n" *domain* ord-host)
           (format port "                  ServerTLSCert: crypto-config/ordererOrganizations/~a/orderers/~a/tls/server.crt\n" *domain* ord-host)))
       (iota *num-orderers* 1))

      (display "        Application:\n            <<: *ApplicationDefaults\n            Organizations:\n" port)
      (for-each (lambda (i) (format port "                - *Org~a\n" i)) (iota *num-orgs* 1))
      (display "            Capabilities:\n                <<: *ApplicationCapabilities\n" port))))

(define (generate-channel-artifacts channel-name profile-name)
  (format #t "\n---> Generazione del blocco del canale '~a' (Fabric 2.5)...\n" channel-name)
  (call-with-output-file "generate-channel-artifacts.sh"
    (lambda (p)
      (display "rm -rf channel-artifacts\n" p)
      (display "mkdir -p channel-artifacts\n" p)
      (let ((docker-cmd (format #f "docker run --rm -v \"$PWD\":/this hyperledger/fabric-tools:~a /bin/bash -c \"cd /this; configtxgen -configPath /this/ -profile ~a -outputBlock ./channel-artifacts/~a.block -channelID ~a\""
				*fabver* profile-name channel-name channel-name)))
	(display docker-cmd p)
	(newline p))
      (display "sudo chown -R $USER:$USER channel-artifacts\n" p)
      (display "  -> Artifacts generati con successo!\n")))
    (sh "chmod +x generate-channel-artifacts.sh"))
    ;;
    ;; =============================================================================
    ;; Generazione Mappa Nodi per /etc/hosts (Risoluzione Domini)
    ;; =============================================================================
    (define (generate-hosts-list)
      (display "\n---> Generazione elenco nomi di dominio (MAPPA_NODI.txt)...\n")
      (call-with-output-file "MAPPA_NODI.txt"
	(lambda (p)
	  (display "# ELENCO DOMINI PER /etc/hosts\n" p)
	  (display "# Copia queste righe nel file /etc/hosts di ogni partecipante\n" p)
	  (display "# Sostituisci 127.0.0.1 con l'IP reale della macchina remota se necessario\n\n" p)
      
	  ;; Orderers
	  (for-each
	   (lambda (i)
             (let ((name (if (= i 1) "orderer" (format #f "orderer~a" i))))
               (format p "127.0.0.1  ~a.~a\n" name *domain*)))
	   (iota *num-orderers* 1))
      
	  ;; Peers (Ciclo su Org e poi su numero peer)
	  (for-each
	   (lambda (o)
             (for-each
              (lambda (p-num)
		(format p "127.0.0.1  peer~a.org~a.~a\n" p-num o *domain*))
              (iota *num-peers* 0)))
	   (iota *num-orgs* 1)))))
;;
(define (generate-peer-base)
  (display "\n---> Generazione base/peer-base.yaml (MODALITÀ BRIDGE)...\n")
  (sh "mkdir -p base")
  (call-with-output-file "base/peer-base.yaml"
    (lambda (p)
      (display "version: '2.4'\n\nservices:\n" p)
      (display "  peer-base:\n" p)
      (format p "    image: hyperledger/fabric-peer:~a\n" *fabver*)
      (display "    privileged: true\n    environment:\n      - CORE_VM_ENDPOINT=unix:///var/run/docker.sock\n      - CORE_VM_DOCKER_ATTACHSTDOUT=true\n      - CORE_VM_DOCKER_ATTACHSTDERR=true\n" p)
      (display "      - FABRIC_LOGGING_SPEC=INFO\n      - CORE_PEER_TLS_ENABLED=true\n      - CORE_PEER_GOSSIP_USELEADERELECTION=true\n      - CORE_PEER_GOSSIP_ORGLEADER=false\n      - CORE_PEER_TLS_CERT_FILE=/etc/hyperledger/fabric/tls/server.crt\n      - CORE_PEER_TLS_KEY_FILE=/etc/hyperledger/fabric/tls/server.key\n      - CORE_PEER_TLS_ROOTCERT_FILE=/etc/hyperledger/fabric/tls/ca.crt\n    working_dir: /opt/gopath/src/github.com/hyperledger/fabric/peer\n    command: peer node start\n\n" p)
      
      (display "  orderer-base:\n" p)
      (format p "    image: hyperledger/fabric-orderer:~a\n" *fabver*)
      (display "    environment:\n" p)
      (display "      - FABRIC_CFG_PATH=/var/hyperledger/orderer\n" p)
      (display "      - FABRIC_LOGGING_SPEC=INFO\n" p)
      (display "      - ORDERER_GENERAL_LISTENADDRESS=0.0.0.0\n" p)
      (display "      - ORDERER_GENERAL_BOOTSTRAPMETHOD=none\n" p)
      (display "      - ORDERER_CHANNELPARTICIPATION_ENABLED=true\n" p)
      (display "      - ORDERER_GENERAL_LOCALMSPID=OrdererMSP\n" p)
      (display "      - ORDERER_GENERAL_LOCALMSPDIR=/var/hyperledger/orderer/msp\n" p)
      (display "      - ORDERER_GENERAL_TLS_ENABLED=true\n" p)
      (display "      - ORDERER_GENERAL_TLS_PRIVATEKEY=/var/hyperledger/orderer/tls/server.key\n" p)
      (display "      - ORDERER_GENERAL_TLS_CERTIFICATE=/var/hyperledger/orderer/tls/server.crt\n" p)
      (display "      - ORDERER_GENERAL_TLS_ROOTCAS=[/var/hyperledger/orderer/tls/ca.crt]\n" p)
      (display "      - ORDERER_ADMIN_TLS_ENABLED=true\n" p)
      (display "      - ORDERER_ADMIN_TLS_PRIVATEKEY=/var/hyperledger/orderer/tls/server.key\n" p)
      (display "      - ORDERER_ADMIN_TLS_CERTIFICATE=/var/hyperledger/orderer/tls/server.crt\n" p)
      (display "      - ORDERER_ADMIN_TLS_CLIENTAUTHREQUIRED=true\n" p)
      (display "      - ORDERER_ADMIN_TLS_CLIENTROOTCAS=[/var/hyperledger/orderer/tls/ca.crt]\n" p)
      (display "    working_dir: /opt/gopath/src/github.com/hyperledger/fabric\n" p)
      (display "    command: orderer\n" p))))
;;

(define (generate-docker-compose-base)
  (display "---> Generazione base/docker-compose-base.yaml (SCHEMA FISSO BRIDGE)...\n")
  (call-with-output-file "base/docker-compose-base.yaml"
    (lambda (p)
      (display "version: '2.4'\n\nservices:\n" p)
      (format p "  peer-base:\n    image: hyperledger/fabric-peer:~a\n\n" *fabver*)
      (format p "  orderer-base:\n    image: hyperledger/fabric-orderer:~a\n" *fabver*)
      (display "    environment:\n" p)
      (display "      - ORDERER_GENERAL_BOOTSTRAPMETHOD=none\n" p)
      (display "      - ORDERER_CHANNELPARTICIPATION_ENABLED=true\n" p))))
;;

(define (generate-hosts)
  (display "\n---> Generazione file di orchestrazione (host*.yaml) in MODALITÀ BRIDGE (IPv4 nativo)...\n")
  (let ((num-hosts (max *num-orgs* *num-orderers*)))
    (for-each
     (lambda (i)
       (let* ((host-name (format #f "host~a" i))
              (yaml-file (format #f "~a.yaml" host-name))
              (up-file   (format #f "~aup.sh" host-name))
              (down-file (format #f "~adown.sh" host-name))
              (has-orderer? (<= i *num-orderers*))
              (has-org?     (<= i *num-orgs*))
              
              (ord-name (if (= i 1) "orderer" (format #f "orderer~a" i)))
              (ord-full-name (format #f "~a.~a" ord-name *domain*))
              (ord-port (+ 7050 (* (- i 1) 100)))
              (ord-admin-port (+ 7053 (* (- i 1) 100)))
              (ord-ops-port (+ 8443 (* (- i 1) 100)))
              
              (org-domain (format #f "org~a.~a" i *domain*))
              (peer0-name (format #f "peer0.~a" org-domain)))

         (call-with-output-file up-file (lambda (p) (format p "#!/bin/bash\ndocker compose -f ~a up -d\n" yaml-file)))
         (sh (format #f "chmod +x ~a" up-file))
         (call-with-output-file down-file (lambda (p) (format p "#!/bin/bash\ndocker compose -f ~a down $*\n" yaml-file)))
         (sh (format #f "chmod +x ~a" down-file))

         (call-with-output-file yaml-file
           (lambda (p)
             (display "volumes:\n" p)
             (when has-orderer? (format p "  ~a:\n" ord-full-name))
             (when has-org? (for-each (lambda (p-num) (format p "  peer~a.~a:\n" p-num org-domain)) (iota *num-peers* 0)))

             (display "\nservices:\n\n" p)
       
             ;; --- SEZIONE ORDERER ---
             (when has-orderer?
               (format p "  ~a:\n    container_name: ~a\n    extends:\n      file: base/docker-compose-base.yaml\n      service: orderer-base\n" ord-full-name ord-full-name)
               (display "    environment:\n" p)
               (display "      - FABRIC_CFG_PATH=/var/hyperledger/orderer\n" p)
               (format p "      - ORDERER_OPERATIONS_LISTENADDRESS=0.0.0.0:~a\n" ord-ops-port)
               (display "      - ORDERER_GENERAL_BOOTSTRAPMETHOD=none\n" p)
               (display "      - ORDERER_CHANNELPARTICIPATION_ENABLED=true\n" p)
               (display "      - ORDERER_GENERAL_LOCALMSPID=OrdererMSP\n" p)
               (display "      - ORDERER_GENERAL_LOCALMSPDIR=/var/hyperledger/orderer/msp\n" p)
               (display "      - ORDERER_GENERAL_TLS_ENABLED=true\n" p)
               (display "      - ORDERER_GENERAL_TLS_PRIVATEKEY=/var/hyperledger/orderer/tls/server.key\n" p)
               (display "      - ORDERER_GENERAL_TLS_CERTIFICATE=/var/hyperledger/orderer/tls/server.crt\n" p)
               (display "      - ORDERER_GENERAL_TLS_ROOTCAS=[/var/hyperledger/orderer/tls/ca.crt]\n" p)
               (format p "      - ORDERER_GENERAL_LISTENADDRESS=0.0.0.0\n")
               (format p "      - ORDERER_GENERAL_LISTENPORT=~a\n" ord-port)
               (format p "      - ORDERER_ADMIN_LISTENADDRESS=0.0.0.0:~a\n" ord-admin-port)
               (display "      - ORDERER_ADMIN_TLS_ENABLED=true\n" p)
               (display "      - ORDERER_ADMIN_TLS_PRIVATEKEY=/var/hyperledger/orderer/tls/server.key\n" p)
               (display "      - ORDERER_ADMIN_TLS_CERTIFICATE=/var/hyperledger/orderer/tls/server.crt\n" p)
               (display "      - ORDERER_ADMIN_TLS_CLIENTAUTHREQUIRED=true\n" p)
               (display "      - ORDERER_ADMIN_TLS_CLIENTROOTCAS=[/var/hyperledger/orderer/tls/ca.crt]\n" p)
               (display "    ports:\n" p)
               (format p "      - \"0.0.0.0:~a:~a\"\n" ord-port ord-port)
               (format p "      - \"0.0.0.0:~a:~a\"\n" ord-admin-port ord-admin-port)
               (format p "      - \"0.0.0.0:~a:~a\"\n" ord-ops-port ord-ops-port)
               (display "    volumes:\n" p)
               (format p "      - ./crypto-config/ordererOrganizations/~a/orderers/~a/msp:/var/hyperledger/orderer/msp\n" *domain* ord-full-name)
               (format p "      - ./crypto-config/ordererOrganizations/~a/orderers/~a/tls/:/var/hyperledger/orderer/tls\n" *domain* ord-full-name)
               (format p "      - ~a:/var/hyperledger/production/orderer\n" ord-full-name)
               (display "    networks:\n" p)
               (format p "      - ~a\n\n" *network-name*))

             ;; --- SEZIONE PEERS ---
             (when has-org?
               (for-each 
                (lambda (p-num)
                  (let* ((peer-full-name (format #f "peer~a.~a" p-num org-domain))
                         (peer-port (+ 7051 (* (- i 1) 100) (* p-num 5)))
                         (cc-port (+ peer-port 1))
                         (ops-port (+ 9443 (* (- i 1) 100) (* p-num 5))))
                    (format p "  ~a:\n    container_name: ~a\n    extends:\n      file: base/docker-compose-base.yaml\n      service: peer-base\n" peer-full-name peer-full-name)
                    (display "    environment:\n" p)
                    (display "      - CORE_CONFIG_PATH=/etc/hyperledger/fabric\n" p)
                    (format p "      - CORE_VM_DOCKER_HOSTCONFIG_NETWORKMODE=~a\n" *network-name*)        
                    (format p "      - CORE_PEER_ID=~a\n" peer-full-name)
                    (format p "      - CORE_PEER_ADDRESS=~a:~a\n" peer-full-name peer-port)
                    (format p "      - CORE_PEER_LISTENADDRESS=0.0.0.0:~a\n" peer-port)
                    (format p "      - CORE_OPERATIONS_LISTENADDRESS=0.0.0.0:~a\n" ops-port)
                    (format p "      - CORE_PEER_CHAINCODEADDRESS=~a:~a\n" peer-full-name cc-port)
                    (format p "      - CORE_PEER_CHAINCODELISTENADDRESS=0.0.0.0:~a\n" cc-port)
                    (format p "      - CORE_PEER_GOSSIP_EXTERNALENDPOINT=~a:~a\n" peer-full-name peer-port)
                    (format p "      - CORE_PEER_LOCALMSPID=Org~aMSP\n" i)
                    (display "      - CORE_PEER_TLS_ENABLED=true\n" p)
                    (display "      - CORE_PEER_TLS_CERT_FILE=/etc/hyperledger/fabric/tls/server.crt\n" p)
                    (display "      - CORE_PEER_TLS_KEY_FILE=/etc/hyperledger/fabric/tls/server.key\n" p)
                    (display "      - CORE_PEER_TLS_ROOTCERT_FILE=/etc/hyperledger/fabric/tls/ca.crt\n" p)
                    (display "      - CORE_PEER_MSPCONFIGPATH=/etc/hyperledger/fabric/msp\n" p)
                    (display "    ports:\n" p)
                    (format p "      - \"0.0.0.0:~a:~a\"\n" peer-port peer-port)
                    (format p "      - \"0.0.0.0:~a:~a\"\n" ops-port ops-port)
                    (display "    volumes:\n" p)
                    (display "      - /var/run/docker.sock:/var/run/docker.sock\n" p)
                    (format p "      - ./crypto-config/peerOrganizations/~a/peers/~a/msp:/etc/hyperledger/fabric/msp\n" org-domain peer-full-name)
                    (format p "      - ./crypto-config/peerOrganizations/~a/peers/~a/tls:/etc/hyperledger/fabric/tls\n" org-domain peer-full-name)
                    (format p "      - ~a:/var/hyperledger/production\n" peer-full-name)
                    (display "    networks:\n" p)
                    (format p "      - ~a\n\n" *network-name*)))
                (iota *num-peers* 0))

               ;; --- SEZIONE CLI ---
               (let* ((cli-name (format #f "cli_org~a" i))
                      (p0-port (+ 7051 (* (- i 1) 100))))
                 (format p "  ~a:\n    container_name: ~a\n    image: hyperledger/fabric-tools:~a\n" cli-name cli-name *fabver*)
                 (display "    environment:\n      - GOPATH=/opt/gopath\n      - CORE_VM_ENDPOINT=unix:///var/run/docker.sock\n" p)
                 (format p "      - CORE_PEER_ID=~a\n      - CORE_PEER_ADDRESS=~a:~a\n      - CORE_PEER_LOCALMSPID=Org~aMSP\n" cli-name peer0-name p0-port i)
                 (display "      - CORE_PEER_TLS_ENABLED=true\n" p)
                 (format p "      - CORE_PEER_TLS_CERT_FILE=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/peerOrganizations/~a/peers/~a/tls/server.crt\n" org-domain peer0-name)
                 (format p "      - CORE_PEER_TLS_KEY_FILE=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/peerOrganizations/~a/peers/~a/tls/server.key\n" org-domain peer0-name)
                 (format p "      - CORE_PEER_TLS_ROOTCERT_FILE=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/peerOrganizations/~a/peers/~a/tls/ca.crt\n" org-domain peer0-name)
                 (format p "      - CORE_PEER_MSPCONFIGPATH=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/peerOrganizations/~a/users/Admin@~a/msp\n" org-domain org-domain)
                 (display "    working_dir: /opt/gopath/src/github.com/hyperledger/fabric/peer\n" p)
                 (display "    command: /bin/bash -c 'while true; do sleep 30; done'\n" p)
                 (display "    volumes:\n        - /var/run/docker.sock:/var/run/docker.sock\n" p)
                 (display "        - ./chaincode/:/opt/gopath/src/github.com/chaincode\n" p)
                 (display "        - ./crypto-config:/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/\n" p)
                 (display "        - ./channel-artifacts:/opt/gopath/src/github.com/hyperledger/fabric/peer/channel-artifacts\n" p)
                 (display "    networks:\n" p)
                 (format p "      - ~a\n\n" *network-name*)))
             
             ;; Dichiarazione finale della rete per il file YAML
             (display "networks:\n" p)
             (format p "  ~a:\n    external: true\n" *network-name*)))))
     (iota num-hosts 1))))


(define (generate-join-channel)
  (display "\n---> Generazione script di avvio canale (join-channel.sh)...\n")
  (call-with-output-file "join-channel.sh"
    (lambda (p)
      (display "#!/bin/bash\n\n" p)
      (display "echo \" 1. Creazione Canale (osnadmin)\"\n" p)
      (for-each
       (lambda (i)
         (let* ((ord-name (if (= i 1) "orderer" (format #f "orderer~a" i)))
                (ord-host (format #f "~a.~a" ord-name *domain*))
                ;; Calcolo dinamico della porta Admin (7053, 7153, 7253...)
                (ord-admin-port (+ 7053 (* (- i 1) 100))))
           
           (format p "docker exec cli_org1 osnadmin channel join \\
  --channelID ~a \\
  --config-block /opt/gopath/src/github.com/hyperledger/fabric/peer/channel-artifacts/~a.block \\
  -o ~a:~a \\
  --ca-file /opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/ordererOrganizations/~a/orderers/~a/tls/ca.crt \\
  --client-cert /opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/ordererOrganizations/~a/orderers/~a/tls/server.crt \\
  --client-key /opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/ordererOrganizations/~a/orderers/~a/tls/server.key\n\n"
                   *channel-id* *channel-id* ord-host ord-admin-port 
                   *domain* ord-host *domain* ord-host *domain* ord-host)))
       (iota *num-orderers* 1))

      (display "\nsleep 3\n\necho \" 2. Join dei Peer\"\n" p)
      (for-each
       (lambda (i)
         (format p "echo \"Org~a joining channel...\"\n" i)
         (format p "docker exec cli_org~a peer channel join -b ./channel-artifacts/~a.block\n" i *channel-id*))
       (iota *num-orgs* 1))))
  (sh "chmod a+x join-channel.sh")
  )

(define (generate-deploy-chaincode)
  (display "\n---> Generazione script di deployment chaincode (deploy-chaincode.sh)...\n")
  (call-with-output-file "deploy-chaincode.sh"
    (lambda (p)
      (display "#!/bin/bash\n\n" p)
      
      (display "if ! command -v jq &> /dev/null; then\n  echo \"Installazione di 'jq' necessaria per il parsing JSON...\"\n  sudo apt update && sudo apt install -y jq\nfi\n\n" p)

      (display "CC_NAME=\"fabcar\"\nCC_VERSION=\"1.0\"\n" p)
      (format p "CHANNEL_NAME=\"~a\"\nDOMAIN=\"~a\"\n" *channel-id* *domain*)
      (display "ORDERER_CA=\"/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/ordererOrganizations/${DOMAIN}/orderers/orderer.${DOMAIN}/tls/ca.crt\"\n\n" p)

      (display "echo \"==========================================================\"\n" p)
      (display "echo \" 0. Pre-Pull Immagini Compilatore (Prevenzione Timeout)\"\n" p)
      (display "echo \"==========================================================\"\n" p)
      (format p "docker pull hyperledger/fabric-ccenv:~a\n" *fabver*)
      (format p "docker pull hyperledger/fabric-baseos:~a\n\n" *fabver*)

      (display "echo \"==========================================================\"\n" p)
      (display "echo \" 1. Inizializzazione Go Mod e Vendoring (via Docker)\"\n" p)
      (display "echo \"==========================================================\"\n" p)
      (display "docker exec cli_org1 bash -c \"cd /opt/gopath/src/github.com/chaincode && if [ ! -f go.mod ]; then go mod init ${CC_NAME}; fi && GO111MODULE=on go mod tidy && GO111MODULE=on go mod vendor\"\n\n" p)

      (display "echo \"==========================================================\"\n" p)
      (display "echo \" 2. Package Chaincode\"\n" p)
      (display "echo \"==========================================================\"\n" p)
      (display "docker exec cli_org1 peer lifecycle chaincode package ./channel-artifacts/${CC_NAME}.tar.gz --path /opt/gopath/src/github.com/chaincode/ --lang golang --label ${CC_NAME}_${CC_VERSION}\n\n" p)

      (display "echo \"==========================================================\"\n" p)
      (display "echo \" 3. Install Chaincode sui Peer\"\n" p)
      (display "echo \"==========================================================\"\n" p)
      (for-each
       (lambda (i)
         (format p "echo \"Installazione su Org~a...\"\n" i)
         (format p "docker exec cli_org~a peer lifecycle chaincode install ./channel-artifacts/${CC_NAME}.tar.gz\n" i))
       (iota *num-orgs* 1))

      ;; ATTESA PER RAFT LEADER
      (display "\necho \"Attendiamo 20 secondi per l'elezione del leader Raft...\"\nsleep 20\n\n" p)

      (display "echo \"==========================================================\"\n" p)
      (display "echo \" 4. Recupero Package ID\"\n" p)
      (display "echo \"==========================================================\"\n" p)
      (display "CC_PACKAGE_ID=$(docker exec cli_org1 peer lifecycle chaincode queryinstalled -O json | jq -r '.installed_chaincodes[] | select(.label==\"'${CC_NAME}_${CC_VERSION}'\") | .package_id')\n" p)
      (display "if [ -z \"$CC_PACKAGE_ID\" ]; then echo \"ERRORE: Package ID non trovato!\"; exit 1; fi\n" p)
      (display "echo \"Package ID: $CC_PACKAGE_ID\"\n\n" p)

      (display "echo \"==========================================================\"\n" p)
      (display "echo \" 5. Calcolo Sequence Versionamento\"\n" p)
      (display "echo \"==========================================================\"\n" p)
      (display "SEQUENCE=$(docker exec cli_org1 peer lifecycle chaincode queryapproved --channelID $CHANNEL_NAME --name $CC_NAME -O json 2>/dev/null | jq -r '.sequence' || echo 0)\n" p)
      (display "if [ \"$SEQUENCE\" == \"null\" ] || [ -z \"$SEQUENCE\" ]; then SEQUENCE=0; fi\n" p)
      (display "SEQUENCE=$((SEQUENCE + 1))\n" p)
      (display "echo \"Sequence calcolato: $SEQUENCE\"\n\n" p)

      (display "echo \"==========================================================\"\n" p)
      (display "echo \" 6. Approve per ogni Organizzazione\"\n" p)
      (display "echo \"==========================================================\"\n" p)
      (for-each
       (lambda (i)
         (format p "echo \"Approvazione Org~a...\"\n" i)
         (format p "docker exec cli_org~a peer lifecycle chaincode approveformyorg -o orderer.${DOMAIN}:7050 --ordererTLSHostnameOverride orderer.${DOMAIN} --tls --cafile $ORDERER_CA --channelID $CHANNEL_NAME --name $CC_NAME --version $CC_VERSION --package-id $CC_PACKAGE_ID --sequence $SEQUENCE\n" i))
       (iota *num-orgs* 1))

;; 7. Commit
      (display "\necho \"==========================================================\"\n" p)
      (display "echo \" 7. Commit del Chaincode sul Canale\"\n" p)
      (display "echo \"==========================================================\"\n" p)
      
      ;; Usiamo esplicitamente l'Orderer 1 (porta 7050) come target della transazione
      (display "COMMIT_CMD=\"docker exec cli_org1 peer lifecycle chaincode commit -o orderer.${DOMAIN}:7050 --ordererTLSHostnameOverride orderer.${DOMAIN} --tls --cafile $ORDERER_CA --channelID $CHANNEL_NAME --name $CC_NAME --version $CC_VERSION --sequence $SEQUENCE\"\n" p)
      
      (for-each
       (lambda (i)
         (let ((org-domain (format #f "org~a.~a" i *domain*))
               (port-peer (+ 7051 (* (- i 1) 100)))) ;; Calcolo dinamico porte (7051, 7151, 7251, 7351)
           (format p "COMMIT_CMD=\"$COMMIT_CMD --peerAddresses peer0.~a:~a --tlsRootCertFiles /opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/peerOrganizations/~a/peers/peer0.~a/tls/ca.crt\"\n" org-domain port-peer org-domain org-domain)))
       (iota *num-orgs* 1))
      
      (display "echo \"Esecuzione stringa di commit...\"\n" p)
      (display "eval $COMMIT_CMD\n\n" p)

      
      (display "echo \"==========================================================\"\n" p)
      (display "echo \" 8. Verifica Commit\"\n" p)
      (display "echo \"==========================================================\"\n" p)
      (display "docker exec cli_org1 peer lifecycle chaincode querycommitted --channelID $CHANNEL_NAME --name $CC_NAME\n" p)))
  (sh "chmod +x deploy-chaincode.sh"))
;;
(define (generate-network-summary)
  (display "\n---> Generazione Riepilogo Rete (NETWORK_SUMMARY.txt)...\n")
  (call-with-output-file "NETWORK_SUMMARY.txt"
    (lambda (p)
      (display "RIEPILOGO PORTE E DOMINI (MODALITÀ HOST)\n" p)
      (display "========================================\n\n" p)
      
      (display "ORDERERS:\n" p)
      (for-each
       (lambda (i)
         (let ((name (if (= i 1) "orderer" (format #f "orderer~a" i)))
               (port (+ 7050 (* (- i 1) 100))))
           (format p "- ~a.~a  -> Porta: ~a\n" name *domain* port)))
       (iota *num-orderers* 1))
      
      (display "\nPEERS:\n" p)
      (for-each
       (lambda (o)
         (for-each
          (lambda (p-num)
            (let ((port (+ 7051 (* (- o 1) 100) (* p-num 5))))
              (format p "- peer~a.org~a.~a -> Porta: ~a\n" p-num o *domain* port)))
          (iota *num-peers* 0)))
       (iota *num-orgs* 1)))))
;;
(define-public (main)
  (display "Inizializzazione ambiente BlockChain (Engine Guile v2.5)\n")
  (load-config)
  (sh "rm -rf crypto-config")
  (sh "mkdir -p crypto-config")
  (call-with-output-file "create_network.sh"
    (lambda (p)
      (display (string-append "docker network create " *network-name*) p)
      ))
  (sh "chmod a+x create_network.sh")
  ;;
  (generate-hosts-list)
  (generate-network-summary)
  (generate-orderers)
  (generate-peers)
  (generate-peer-base)
  (generate-docker-compose-base)
  (generate-configtx)
  (generate-channel-artifacts *channel-id* "TwoOrgsChannel")
  (generate-hosts)
  (generate-join-channel)
  (generate-deploy-chaincode)
  (display "\n✅ Operazione completata con successo. Rete pronta per l'avvio.\n"))

;;(main)

