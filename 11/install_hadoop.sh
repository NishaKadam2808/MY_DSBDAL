#!/bin/bash

echo "🚀 Hadoop Setup Starting..."

# -------------------------------
# 1. Install dependencies
# -------------------------------
sudo apt update
sudo apt install -y openjdk-11-jdk openssh-server wget

# -------------------------------
# 2. Detect JAVA_HOME
# -------------------------------
JAVA_PATH=$(readlink -f $(which java))
JAVA_HOME_PATH=$(dirname $(dirname $JAVA_PATH))

echo "☕ JAVA_HOME: $JAVA_HOME_PATH"

# -------------------------------
# 3. Setup SSH
# -------------------------------
if [ ! -f ~/.ssh/id_rsa ]; then
    ssh-keygen -t rsa -P "" -f ~/.ssh/id_rsa
fi

cat ~/.ssh/id_rsa.pub >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
ssh -o StrictHostKeyChecking=no localhost exit

# -------------------------------
# 4. Download Hadoop
# -------------------------------
cd ~

if [ ! -d "$HOME/hadoop" ]; then
    echo "⬇️ Downloading Hadoop..."
    wget https://downloads.apache.org/hadoop/common/hadoop-3.3.6/hadoop-3.3.6.tar.gz
    tar -xzf hadoop-3.3.6.tar.gz
    mv hadoop-3.3.6 hadoop
else
    echo "✅ Hadoop already exists"
fi

# -------------------------------
# 5. Set environment variables
# -------------------------------
grep -qxF 'export HADOOP_HOME=$HOME/hadoop' ~/.bashrc || cat >> ~/.bashrc <<EOL

export JAVA_HOME=$JAVA_HOME_PATH
export HADOOP_HOME=\$HOME/hadoop
export PATH=\$PATH:\$HADOOP_HOME/bin:\$HADOOP_HOME/sbin:\$JAVA_HOME/bin
EOL

# 🔥 IMPORTANT FIX (apply immediately)
source ~/.bashrc

# Backup export (for current shell safety)
export JAVA_HOME=$JAVA_HOME_PATH
export HADOOP_HOME=$HOME/hadoop
export PATH=$PATH:$HADOOP_HOME/bin:$HADOOP_HOME/sbin:$JAVA_HOME/bin

echo "✅ Environment variables loaded"

# -------------------------------
# 6. Verify
# -------------------------------
hadoop version || { echo "❌ Hadoop not working"; exit 1; }

# -------------------------------
# 7. Ask user (IMPORTANT)
# -------------------------------
echo ""
read -p "👉 Do you want to install HDFS and YARN as well? (y/n): " choice

if [[ "$choice" == "y" ]]; then

    echo "🛠️ Configuring HDFS + YARN..."

    cd $HADOOP_HOME/etc/hadoop

    # core-site.xml
    cat > core-site.xml <<EOF
<configuration>
  <property>
    <name>fs.defaultFS</name>
    <value>hdfs://localhost:9000</value>
  </property>
</configuration>
EOF

    mkdir -p ~/hadoopdata/hdfs/namenode
    mkdir -p ~/hadoopdata/hdfs/datanode

    # hdfs-site.xml
    cat > hdfs-site.xml <<EOF
<configuration>
  <property>
    <name>dfs.replication</name>
    <value>1</value>
  </property>
  <property>
    <name>dfs.namenode.name.dir</name>
    <value>file://$HOME/hadoopdata/hdfs/namenode</value>
  </property>
  <property>
    <name>dfs.datanode.data.dir</name>
    <value>file://$HOME/hadoopdata/hdfs/datanode</value>
  </property>
</configuration>
EOF

    # mapred-site.xml
    cat > mapred-site.xml <<EOF
<configuration>
  <property>
    <name>mapreduce.framework.name</name>
    <value>yarn</value>
  </property>
</configuration>
EOF

    # yarn-site.xml
    cat > yarn-site.xml <<EOF
<configuration>
  <property>
    <name>yarn.nodemanager.aux-services</name>
    <value>mapreduce_shuffle</value>
  </property>
</configuration>
EOF

    # root fix
    cat >> $HADOOP_HOME/etc/hadoop/hadoop-env.sh <<EOL
export HDFS_NAMENODE_USER=root
export HDFS_DATANODE_USER=root
export HDFS_SECONDARYNAMENODE_USER=root
export YARN_RESOURCEMANAGER_USER=root
export YARN_NODEMANAGER_USER=root
EOL

    echo "💽 Formatting NameNode..."
    hdfs namenode -format

    echo "▶️ Starting HDFS..."
    start-dfs.sh

    echo "▶️ Starting YARN..."
    start-yarn.sh

    echo "📊 Running services:"
    jps

else
    echo "✅ Skipping HDFS/YARN (Local Mode)"
fi

# -------------------------------
# 8. FINAL INSTRUCTIONS
# -------------------------------
echo ""
echo "🎯 HOW TO RUN WORDCOUNT:"
echo ""
echo "1. Move to home directory (IMPORTANT):"
echo "   cd ~"
echo ""
echo "2. Create project folder:"
echo "   mkdir wc_project && cd wc_project"
echo ""
echo "3. Create input:"
echo "   mkdir input"
echo "   echo \"hello hadoop hello\" > input/file.txt"
echo ""
echo "4. Compile:"
echo "   javac -classpath \"\$(hadoop classpath)\" -d . WordCount.java"
echo ""
echo "5. Create jar (IMPORTANT):"
echo "   jar -cvf wc.jar *.class"
echo ""
echo "6. Run in LOCAL mode (IMPORTANT):"
echo "   hadoop jar wc.jar WordCount -D mapreduce.framework.name=local -D fs.defaultFS=file:/// input output"
echo ""
echo "7. Output:"
echo "   cat output/part-r-00000"
echo ""
echo "✅ Setup Complete!"