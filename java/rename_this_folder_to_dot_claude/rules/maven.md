---
paths:
  - "**/pom.xml"
  - "**/.mvn/**"
---

# Maven Standards

## Version Management (Strict)

**NEVER hardcode versions in `<dependency>` blocks.**

### Correct

```xml
<properties>
    <java.version>21</java.version>
    <spring-boot.version>3.2.0</spring-boot.version>
    <mapstruct.version>1.5.5.Final</mapstruct.version>
    <testcontainers.version>1.19.3</testcontainers.version>
</properties>

<dependencies>
    <dependency>
        <groupId>org.mapstruct</groupId>
        <artifactId>mapstruct</artifactId>
        <version>${mapstruct.version}</version>
    </dependency>
</dependencies>
```

### Incorrect

```xml
<!-- ❌ NEVER do this -->
<dependency>
    <groupId>org.mapstruct</groupId>
    <artifactId>mapstruct</artifactId>
    <version>1.5.5.Final</version>  <!-- Hardcoded! -->
</dependency>
```

## BOM Imports

Use dependency management for consistent versions:

```xml
<dependencyManagement>
    <dependencies>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-dependencies</artifactId>
            <version>${spring-boot.version}</version>
            <type>pom</type>
            <scope>import</scope>
        </dependency>
        <dependency>
            <groupId>org.testcontainers</groupId>
            <artifactId>testcontainers-bom</artifactId>
            <version>${testcontainers.version}</version>
            <type>pom</type>
            <scope>import</scope>
        </dependency>
    </dependencies>
</dependencyManagement>
```

## Essential Plugins

### Enforcer Plugin

```xml
<plugin>
    <groupId>org.apache.maven.plugins</groupId>
    <artifactId>maven-enforcer-plugin</artifactId>
    <executions>
        <execution>
            <id>enforce</id>
            <goals><goal>enforce</goal></goals>
            <configuration>
                <rules>
                    <requireMavenVersion>
                        <version>3.8.0</version>
                    </requireMavenVersion>
                    <requireJavaVersion>
                        <version>21</version>
                    </requireJavaVersion>
                    <banDuplicatePomDependencyVersions/>
                </rules>
            </configuration>
        </execution>
    </executions>
</plugin>
```

### Spotless (Formatting)

```xml
<plugin>
    <groupId>com.diffplug.spotless</groupId>
    <artifactId>spotless-maven-plugin</artifactId>
    <version>${spotless.version}</version>
    <configuration>
        <java>
            <googleJavaFormat>
                <version>1.17.0</version>
            </googleJavaFormat>
            <importOrder/>
            <removeUnusedImports/>
        </java>
    </configuration>
</plugin>
```

### JaCoCo (Coverage)

```xml
<plugin>
    <groupId>org.jacoco</groupId>
    <artifactId>jacoco-maven-plugin</artifactId>
    <version>${jacoco.version}</version>
    <executions>
        <execution>
            <goals><goal>prepare-agent</goal></goals>
        </execution>
        <execution>
            <id>report</id>
            <phase>test</phase>
            <goals><goal>report</goal></goals>
        </execution>
        <execution>
            <id>check</id>
            <goals><goal>check</goal></goals>
            <configuration>
                <rules>
                    <rule>
                        <element>BUNDLE</element>
                        <limits>
                            <limit>
                                <counter>LINE</counter>
                                <value>COVEREDRATIO</value>
                                <minimum>0.80</minimum>
                            </limit>
                        </limits>
                    </rule>
                </rules>
            </configuration>
        </execution>
    </executions>
</plugin>
```

## Critical Commands

```bash
# Build & Compile
mvn clean compile

# Full Install (skip tests for speed)
mvn clean install -DskipTests

# Run Tests
mvn test

# Run Single Test
mvn test -Dtest=ClassName

# Lint/Format
mvn spotless:apply

# Run Application
mvn spring-boot:run -Dspring-boot.run.profiles=dev

# Generate Coverage Report
mvn test jacoco:report

# Check Dependencies for Vulnerabilities
mvn org.owasp:dependency-check-maven:check
```

## Multi-Module Structure

```
parent-project/
├── pom.xml                 # Parent POM
├── common/
│   └── pom.xml            # Shared utilities
├── domain/
│   └── pom.xml            # Domain entities
├── application/
│   └── pom.xml            # Services
└── api/
    └── pom.xml            # REST layer
```

### Parent POM

```xml
<modules>
    <module>common</module>
    <module>domain</module>
    <module>application</module>
    <module>api</module>
</modules>

<dependencyManagement>
    <!-- Define all versions here -->
</dependencyManagement>
```
